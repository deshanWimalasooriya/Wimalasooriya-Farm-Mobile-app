import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Computes horizontal plot width so each point has generous breathing room
/// while small datasets fill the available viewport width cleanly.
double computeScrollChartWidth({
  required double viewportWidth,
  required int pointCount,
  double slotWidth = 60.0,
  double trailingPadding = 24.0,
}) {
  final safeViewport =
      (viewportWidth.isFinite && viewportWidth > 0) ? viewportWidth : 280.0;
  final safeCount = pointCount < 1 ? 1 : pointCount;
  return math.max(safeViewport, safeCount * slotWidth + trailingPadding);
}

/// Renders a synchronized pinned left Y-axis column alongside a horizontally
/// scrollable `fl_chart` plot area that auto-positions on the latest (rightmost)
/// data point whenever [scrollKey] or dataset length changes.
class HorizontalScrollableChartViewport extends StatefulWidget {
  final double height;
  final double minY;
  final double maxY;
  final double yInterval;
  final String Function(double value) yLabelBuilder;
  final int pointCount;
  final double slotWidth;
  final double bottomReservedSize;
  final double topPadding;
  final String scrollKey;
  final bool isDark;
  final Widget Function(double plotWidth) chartBuilder;

  const HorizontalScrollableChartViewport({
    super.key,
    required this.height,
    required this.minY,
    required this.maxY,
    required this.yInterval,
    required this.yLabelBuilder,
    required this.pointCount,
    required this.scrollKey,
    required this.isDark,
    required this.chartBuilder,
    this.slotWidth = 60.0,
    this.bottomReservedSize = 36.0,
    this.topPadding = 12.0,
  });

  @override
  State<HorizontalScrollableChartViewport> createState() =>
      _HorizontalScrollableChartViewportState();
}

class _HorizontalScrollableChartViewportState
    extends State<HorizontalScrollableChartViewport> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scheduleScrollToLatest();
  }

  @override
  void didUpdateWidget(covariant HorizontalScrollableChartViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollKey != widget.scrollKey ||
        oldWidget.pointCount != widget.pointCount) {
      _scheduleScrollToLatest();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleScrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      if (maxExtent > 0) {
        _scrollController.jumpTo(maxExtent);
      }
    });
  }

  List<double> _buildYTickValues() {
    final interval = widget.yInterval > 0 ? widget.yInterval : 1.0;
    final minY = widget.minY;
    final maxY = widget.maxY > minY ? widget.maxY : minY + interval;
    final ticks = <double>[];
    double cursor = minY;
    int guard = 0;
    while (cursor <= maxY + (interval * 0.01) && guard < 12) {
      ticks.add(cursor);
      cursor += interval;
      guard++;
    }
    if (ticks.length < 2) {
      return [maxY, minY];
    }
    return ticks.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final yTicks = _buildYTickValues();
    final tickColor =
        widget.isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return SizedBox(
      height: widget.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Pinned Left Y-Axis Scale Column
          SizedBox(
            width: 52,
            child: Padding(
              padding: EdgeInsets.only(
                top: widget.topPadding,
                bottom: widget.bottomReservedSize,
                right: 6,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: yTicks
                    .map(
                      (val) => Text(
                        widget.yLabelBuilder(val),
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: tickColor,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),

          // Horizontally Scrollable Plot Area
          Expanded(
            child: LayoutBuilder(
              builder: (ctx, constraints) {
                final plotWidth = computeScrollChartWidth(
                  viewportWidth: constraints.maxWidth,
                  pointCount: widget.pointCount,
                  slotWidth: widget.slotWidth,
                );
                return SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: plotWidth,
                    height: widget.height,
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: widget.topPadding,
                        right: 16,
                      ),
                      child: widget.chartBuilder(plotWidth),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
