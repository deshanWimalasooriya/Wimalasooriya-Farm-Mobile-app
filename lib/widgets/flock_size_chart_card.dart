import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';
import '../models/farm_models.dart';
import '../providers/farm_providers.dart';

class FlockDailyPoint {
  final DateTime date;
  final int count;
  final int? deltaFromPrevious;

  const FlockDailyPoint({
    required this.date,
    required this.count,
    this.deltaFromPrevious,
  });
}

class FlockYAxisMetrics {
  final double minY;
  final double maxY;
  final double interval;
  final int divisor;
  final String unitHint;

  const FlockYAxisMetrics({
    required this.minY,
    required this.maxY,
    required this.interval,
    required this.divisor,
    required this.unitHint,
  });
}

class FlockSizeChartCard extends ConsumerStatefulWidget {
  final AsyncValue<List<FlockLedgerEntry>> asyncLogs;
  final int currentHenCount;
  final bool isDark;

  const FlockSizeChartCard({
    super.key,
    required this.asyncLogs,
    required this.currentHenCount,
    required this.isDark,
  });

  static const List<String> timeRanges = ['7D', '30D', '90D', '1Y', 'All'];
  static const List<(int, String)> scaleOptions = [
    (0, 'Auto'),
    (1, '1s'),
    (10, '10s'),
    (100, '100s'),
    (1000, '1000s'),
  ];

  /// Reconstructs end-of-day chronological flock counts anchored to
  /// [currentHenCount] (or accumulated forward from 0 if null), eliminating
  /// same-day vertical zigzags.
  static List<FlockDailyPoint> buildDailySeries(
    List<FlockLedgerEntry> logs, {
    int? currentHenCount,
    DateTime? fallbackDate,
  }) {
    if (logs.isEmpty) return const [];

    final anchorNow = fallbackDate ?? DateTime.now();
    // Reverse first so entries with identical timestamps preserve creation order
    // when input comes newest-first from Firestore.
    final indexed = logs.reversed.toList();
    indexed.sort((a, b) {
      final ta = a.timestamp ?? anchorNow;
      final tb = b.timestamp ?? anchorNow;
      return ta.compareTo(tb);
    });

    final countsAfterEntry = List<int>.filled(indexed.length, 0);

    if (currentHenCount != null) {
      int running = currentHenCount < 0 ? 0 : currentHenCount;
      for (int i = indexed.length - 1; i >= 0; i--) {
        countsAfterEntry[i] = running;
        final e = indexed[i];
        final isReset = e.reason.toLowerCase().contains('reset') && e.count == 0;
        if (isReset) {
          running = 0;
        } else if (e.action == 'add') {
          running = (running - e.count) < 0 ? 0 : (running - e.count);
        } else {
          running = running + e.count;
        }
      }
    } else {
      int running = 0;
      for (int i = 0; i < indexed.length; i++) {
        final e = indexed[i];
        final isReset = e.reason.toLowerCase().contains('reset') && e.count == 0;
        if (isReset) {
          running = 0;
        } else if (e.action == 'add') {
          running += e.count;
        } else {
          running = (running - e.count) < 0 ? 0 : (running - e.count);
        }
        countsAfterEntry[i] = running;
      }
    }

    // Aggregate to end-of-day value per calendar date.
    final Map<DateTime, int> dailyMap = {};
    for (int i = 0; i < indexed.length; i++) {
      final dt = indexed[i].timestamp ?? anchorNow;
      final day = DateTime(dt.year, dt.month, dt.day);
      dailyMap[day] = countsAfterEntry[i];
    }

    final sortedDays = dailyMap.keys.toList()..sort();
    final result = <FlockDailyPoint>[];
    for (int i = 0; i < sortedDays.length; i++) {
      final day = sortedDays[i];
      final val = dailyMap[day]!;
      final prev = i > 0 ? dailyMap[sortedDays[i - 1]] : null;
      result.add(
        FlockDailyPoint(
          date: day,
          count: val,
          deltaFromPrevious: prev != null ? (val - prev) : null,
        ),
      );
    }
    return result;
  }

  /// Filters daily series by selected range (`7D`, `30D`, `90D`, `1Y`, `All`)
  /// and optionally falls back to `All` when default recent data is sparse.
  static ({
    List<FlockDailyPoint> points,
    String effectiveRange,
    bool didAutoFallback,
  }) filterSeriesByRange({
    required List<FlockDailyPoint> fullSeries,
    required String requestedRange,
    bool allowAutoFallback = false,
    DateTime? referenceDate,
  }) {
    if (fullSeries.isEmpty || requestedRange == 'All') {
      return (
        points: fullSeries,
        effectiveRange: 'All',
        didAutoFallback: false,
      );
    }

    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final DateTime cutoff;
    switch (requestedRange) {
      case '7D':
        cutoff = today.subtract(const Duration(days: 7));
        break;
      case '90D':
        cutoff = today.subtract(const Duration(days: 90));
        break;
      case '1Y':
        cutoff = DateTime(today.year - 1, today.month, today.day);
        break;
      case '30D':
      default:
        cutoff = today.subtract(const Duration(days: 30));
        break;
    }

    final filtered =
        fullSeries.where((p) => !p.date.isBefore(cutoff)).toList();

    if (allowAutoFallback &&
        filtered.length < 2 &&
        fullSeries.length > filtered.length) {
      return (
        points: fullSeries,
        effectiveRange: 'All',
        didAutoFallback: true,
      );
    }

    return (
      points: filtered,
      effectiveRange: requestedRange,
      didAutoFallback: false,
    );
  }

  static double _snapNiceInterval(double roughInterval) {
    if (!roughInterval.isFinite || roughInterval <= 0) return 1.0;
    const niceSteps = <double>[
      0.5,
      1,
      2,
      2.5,
      5,
      10,
      25,
      50,
      100,
      250,
      500,
      1000,
      2500,
      5000,
      10000,
      25000,
      50000,
      100000,
    ];
    for (final step in niceSteps) {
      if (step >= roughInterval) return step;
    }
    final magnitude =
        math.pow(10, (math.log(roughInterval) / math.ln10).floor()).toDouble();
    final norm = roughInterval / magnitude;
    if (norm <= 1) return magnitude;
    if (norm <= 2) return 2 * magnitude;
    if (norm <= 2.5) return 2.5 * magnitude;
    if (norm <= 5) return 5 * magnitude;
    return 10 * magnitude;
  }

  /// Calculates rounded, crash-proof Y-axis bounds and horizontal grid interval.
  static FlockYAxisMetrics computeYAxisMetrics({
    required List<FlockDailyPoint> points,
    required int scaleFactor,
  }) {
    final safeScale = (scaleFactor == 0 ||
            scaleFactor == 1 ||
            scaleFactor == 10 ||
            scaleFactor == 100 ||
            scaleFactor == 1000)
        ? scaleFactor
        : 0;
    final divisor = safeScale == 0 ? 1 : safeScale;
    final unitHint = switch (safeScale) {
      1 => 'Hens (1s)',
      10 => 'Hens (×10)',
      100 => 'Hens (×100)',
      1000 => 'Hens (k)',
      _ => 'Hens (Auto)',
    };

    if (points.isEmpty) {
      return FlockYAxisMetrics(
        minY: 0,
        maxY: 10,
        interval: 2.5,
        divisor: divisor,
        unitHint: unitHint,
      );
    }

    double minScaled = double.infinity;
    double maxScaled = 0.0;
    for (final p in points) {
      final safeCount = p.count < 0 ? 0 : p.count;
      final scaled = safeCount / divisor;
      if (scaled < minScaled) minScaled = scaled;
      if (scaled > maxScaled) maxScaled = scaled;
    }
    if (!minScaled.isFinite) minScaled = 0.0;

    final double rawMin;
    final double rawMax;
    if ((maxScaled - minScaled).abs() < 1e-6) {
      // Single point or completely flat line
      if (maxScaled <= 0) {
        return FlockYAxisMetrics(
          minY: 0,
          maxY: 4,
          interval: 1,
          divisor: divisor,
          unitHint: unitHint,
        );
      }
      final pad = math.max(maxScaled * 0.14, divisor == 1 ? 5.0 : 1.0);
      rawMin = math.max(0.0, minScaled - pad);
      rawMax = maxScaled + pad;
    } else {
      final span = maxScaled - minScaled;
      rawMin = math.max(0.0, minScaled - span * 0.12);
      rawMax = maxScaled + span * 0.14;
    }

    final roughStep = math.max((rawMax - rawMin) / 4.0, divisor == 1 ? 1.0 : 0.5);
    final interval = _snapNiceInterval(roughStep);

    double minY = math.max(0.0, (rawMin / interval).floorToDouble() * interval);
    double maxY = (rawMax / interval).ceilToDouble() * interval;
    if (maxY <= minY) {
      maxY = minY + interval * 2;
    }

    return FlockYAxisMetrics(
      minY: minY,
      maxY: maxY,
      interval: interval,
      divisor: divisor,
      unitHint: unitHint,
    );
  }

  static String formatYAxisTick(double yValue, int scaleFactor) {
    if (scaleFactor == 0) {
      // Auto compact formatting on raw values
      if (yValue >= 1000000) {
        final m = yValue / 1000000.0;
        return '${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
      }
      if (yValue >= 1000) {
        final k = yValue / 1000.0;
        return '${k == k.roundToDouble() ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
      }
      return yValue.round().toString();
    }
    if (scaleFactor == 1000) {
      return yValue == yValue.roundToDouble()
          ? '${yValue.toStringAsFixed(0)}k'
          : '${yValue.toStringAsFixed(1)}k';
    }
    return yValue == yValue.roundToDouble()
        ? yValue.toStringAsFixed(0)
        : yValue.toStringAsFixed(1);
  }

  @override
  ConsumerState<FlockSizeChartCard> createState() => _FlockSizeChartCardState();
}

class _FlockSizeChartCardState extends ConsumerState<FlockSizeChartCard> {
  bool _userPickedRange = false;
  final _intFmt = NumberFormat('#,##0');

  @override
  Widget build(BuildContext context) {
    final selectedRange = ref.watch(flockChartRangeProvider);
    final selectedScale = ref.watch(flockChartScaleProvider);
    final isDark = widget.isDark;

    const primaryGreen = Color(0xFF10B981);
    const mutedRed = Color(0xFFEF4444);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: widget.asyncLogs.when(
        loading: () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              isDark: isDark,
              displayedCount: widget.currentHenCount,
              netChange: 0,
              showDelta: false,
            ),
            const SizedBox(height: 14),
            const SizedBox(
              height: 250,
              child: Center(
                child: CircularProgressIndicator(color: primaryGreen),
              ),
            ),
          ],
        ),
        error: (_, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              isDark: isDark,
              displayedCount: widget.currentHenCount,
              netChange: 0,
              showDelta: false,
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 250,
              child: Center(
                child: Text(
                  'Unable to load flock history right now.',
                  style: TextStyle(
                    color: isDark ? Colors.white60 : Colors.black54,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
        data: (logs) {
          final fullSeries = FlockSizeChartCard.buildDailySeries(
            logs,
            currentHenCount: widget.currentHenCount,
          );
          final rangeResult = FlockSizeChartCard.filterSeriesByRange(
            fullSeries: fullSeries,
            requestedRange: selectedRange,
            allowAutoFallback: !_userPickedRange && selectedRange == '30D',
          );

          final points = rangeResult.points;
          final effectiveRange = rangeResult.effectiveRange;
          final yMetrics = FlockSizeChartCard.computeYAxisMetrics(
            points: points,
            scaleFactor: selectedScale,
          );

          final latestCount = points.isNotEmpty
              ? points.last.count
              : (widget.currentHenCount < 0 ? 0 : widget.currentHenCount);
          final netChange =
              points.length >= 2 ? (points.last.count - points.first.count) : 0;

          final isLongRange =
              effectiveRange == '1Y' || effectiveRange == 'All';
          final xDateFmt = DateFormat(isLongRange ? 'MMM yy' : 'MMM d');
          final tooltipDateFmt = DateFormat('MMM dd, yyyy');

          final n = points.length;
          final spots = List<FlSpot>.generate(
            n,
            (i) => FlSpot(
              i.toDouble(),
              (points[i].count < 0 ? 0 : points[i].count) / yMetrics.divisor,
            ),
          );

          final double minX = n == 1 ? -1.0 : 0.0;
          final double maxX = n == 1 ? 1.0 : math.max((n - 1).toDouble(), 1.0);
          final int xStep =
              n <= 5 ? 1 : math.max(((n - 1) / 4.0).ceil(), 1);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(
                isDark: isDark,
                displayedCount: latestCount,
                netChange: netChange,
                showDelta: points.length >= 2,
                unitHint: yMetrics.unitHint,
                didAutoFallback: rangeResult.didAutoFallback,
              ),
              const SizedBox(height: 12),

              // Time Range & Y-Axis Scale Controls
              _buildControlsBar(
                isDark: isDark,
                activeRange: effectiveRange,
                activeScale: selectedScale,
                primaryGreen: primaryGreen,
              ),
              const SizedBox(height: 16),

              if (points.isEmpty)
                SizedBox(
                  height: 250,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.show_chart_rounded,
                          size: 40,
                          color: isDark ? Colors.white24 : Colors.black26,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No flock records for $selectedRange',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Try selecting a wider range such as 90D or All.',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white38 : Colors.black38,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 250,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, right: 14),
                    child: LineChart(
                      LineChartData(
                        minX: minX,
                        maxX: maxX,
                        minY: yMetrics.minY,
                        maxY: yMetrics.maxY,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: yMetrics.interval,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: (isDark ? Colors.white : Colors.black)
                                .withValues(alpha: 0.10),
                            strokeWidth: 1,
                            dashArray: const [4, 4],
                          ),
                        ),
                        borderData: FlBorderData(
                          show: true,
                          border: Border(
                            left: BorderSide(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.16),
                              width: 1,
                            ),
                            bottom: BorderSide(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.16),
                              width: 1,
                            ),
                          ),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 48,
                              interval: yMetrics.interval,
                              getTitlesWidget: (value, meta) {
                                if (value < yMetrics.minY - 0.001 ||
                                    value > yMetrics.maxY + 0.001) {
                                  return const SizedBox.shrink();
                                }
                                return SideTitleWidget(
                                  meta: meta,
                                  space: 6,
                                  child: Text(
                                    FlockSizeChartCard.formatYAxisTick(
                                      value,
                                      selectedScale,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                      color: isDark
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 28,
                              interval: 1,
                              getTitlesWidget: (value, meta) {
                                final idx = value.round();
                                if ((value - idx).abs() > 0.01 ||
                                    idx < 0 ||
                                    idx >= n) {
                                  return const SizedBox.shrink();
                                }
                                if (n > 1 && idx % xStep != 0) {
                                  return const SizedBox.shrink();
                                }
                                return SideTitleWidget(
                                  meta: meta,
                                  space: 6,
                                  child: Text(
                                    xDateFmt.format(points[idx].date),
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: isDark
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineTouchData: LineTouchData(
                          enabled: true,
                          handleBuiltInTouches: true,
                          getTouchedSpotIndicator: (barData, spotIndexes) {
                            return spotIndexes.map((_) {
                              return TouchedSpotIndicatorData(
                                FlLine(
                                  color: primaryGreen.withValues(alpha: 0.45),
                                  strokeWidth: 1.2,
                                  dashArray: const [3, 3],
                                ),
                                FlDotData(
                                  show: true,
                                  getDotPainter: (spot, pct, bar, idx) =>
                                      FlDotCirclePainter(
                                    radius: 4.5,
                                    color: primaryGreen,
                                    strokeWidth: 2,
                                    strokeColor: Colors.white,
                                  ),
                                ),
                              );
                            }).toList();
                          },
                          touchTooltipData: LineTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            tooltipBorderRadius: BorderRadius.circular(10),
                            getTooltipColor: (_) => const Color(0xFF0F172A),
                            getTooltipItems: (touchedSpots) {
                              return touchedSpots.map((touched) {
                                final idx = touched.spotIndex.clamp(0, n - 1);
                                final pt = points[idx];
                                final delta = pt.deltaFromPrevious;
                                final deltaText = delta == null
                                    ? ''
                                    : (delta > 0
                                        ? '\n+${_intFmt.format(delta)} Hens'
                                        : delta < 0
                                            ? '\n${_intFmt.format(delta)} Hens'
                                            : '\nNo change');
                                final deltaColor = delta == null || delta == 0
                                    ? const Color(0xFF94A3B8)
                                    : (delta > 0
                                        ? const Color(0xFF6EE7B7)
                                        : mutedRed);

                                return LineTooltipItem(
                                  '${tooltipDateFmt.format(pt.date)}\n',
                                  const TextStyle(
                                    color: Color(0xFFCBD5E1),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '${_intFmt.format(pt.count)} Hens',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                    if (deltaText.isNotEmpty)
                                      TextSpan(
                                        text: deltaText,
                                        style: TextStyle(
                                          color: deltaColor,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                );
                              }).toList();
                            },
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: n > 2,
                            preventCurveOverShooting: true,
                            curveSmoothness: 0.25,
                            color: primaryGreen,
                            barWidth: 2.5,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: n <= 12,
                              getDotPainter: (spot, pct, bar, idx) =>
                                  FlDotCirclePainter(
                                radius: n == 1 ? 5.0 : 3.0,
                                color: primaryGreen,
                                strokeWidth: 1.5,
                                strokeColor: isDark
                                    ? AppColors.darkCardSurface
                                    : Colors.white,
                              ),
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                colors: [
                                  primaryGreen.withValues(alpha: 0.24),
                                  primaryGreen.withValues(alpha: 0.0),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader({
    required bool isDark,
    required int displayedCount,
    required int netChange,
    required bool showDelta,
    String unitHint = '',
    bool didAutoFallback = false,
  }) {
    final isPositive = netChange >= 0;
    final changeColor = netChange == 0
        ? (isDark ? Colors.white54 : Colors.black54)
        : (isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444));
    final changeStr = netChange > 0
        ? '+${_intFmt.format(netChange)}'
        : _intFmt.format(netChange);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Flock Size Over Time',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.lightNavy,
                ),
              ),
            ),
            if (unitHint.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                didAutoFallback ? '$unitHint • All' : unitHint,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white54 : Colors.black54,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Flexible(
              child: Text(
                '${_intFmt.format(displayedCount)} Hens',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isDark ? Colors.white : AppColors.lightNavy,
                ),
              ),
            ),
            if (showDelta) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: changeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: changeColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      netChange > 0
                          ? Icons.trending_up_rounded
                          : (netChange < 0
                              ? Icons.trending_down_rounded
                              : Icons.trending_flat_rounded),
                      size: 13,
                      color: changeColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      changeStr,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: changeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildControlsBar({
    required bool isDark,
    required String activeRange,
    required int activeScale,
    required Color primaryGreen,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final range in FlockSizeChartCard.timeRanges) ...[
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: ChoiceChip(
                label: Text(range),
                selected: activeRange == range,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                selectedColor: primaryGreen,
                backgroundColor:
                    isDark ? const Color(0xFF0B1B3D) : const Color(0xFFF1F5F9),
                labelStyle: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: activeRange == range
                      ? Colors.white
                      : (isDark ? Colors.white70 : AppColors.lightNavy),
                ),
                onSelected: (_) {
                  setState(() => _userPickedRange = true);
                  ref.read(flockChartRangeProvider.notifier).state = range;
                },
              ),
            ),
          ],
          Container(
            height: 20,
            width: 1,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.16),
          ),
          for (final entry in FlockSizeChartCard.scaleOptions) ...[
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: ChoiceChip(
                label: Text(entry.$2),
                selected: activeScale == entry.$1,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                selectedColor: AppColors.darkPrimaryGold,
                backgroundColor:
                    isDark ? const Color(0xFF0B1B3D) : const Color(0xFFF1F5F9),
                labelStyle: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: activeScale == entry.$1
                      ? const Color(0xFF0B1B3D)
                      : (isDark ? Colors.white70 : AppColors.lightNavy),
                ),
                onSelected: (_) {
                  ref.read(flockChartScaleProvider.notifier).state = entry.$1;
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
