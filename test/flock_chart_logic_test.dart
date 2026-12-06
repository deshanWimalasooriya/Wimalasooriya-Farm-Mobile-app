import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/farm_models.dart';
import 'package:wimalasooriya_farm/widgets/flock_size_chart_card.dart';

void main() {
  group('FlockSizeChartCard.buildDailySeries', () {
    test('handles 0 records cleanly', () {
      final series = FlockSizeChartCard.buildDailySeries(
        const [],
        currentHenCount: 0,
      );
      expect(series, isEmpty);

      final yMetrics = FlockSizeChartCard.computeYAxisMetrics(
        points: series,
        scaleFactor: 0,
      );
      expect(yMetrics.maxY, greaterThan(yMetrics.minY));
      expect(yMetrics.interval, greaterThan(0));
    });

    test('handles 1 record anchored to currentHenCount', () {
      final entry = FlockLedgerEntry(
        id: '1',
        action: 'add',
        count: 500,
        reason: 'New Batch',
        loggedBy: 'Admin',
        timestamp: DateTime(2026, 12, 1, 10, 0),
      );

      final series = FlockSizeChartCard.buildDailySeries(
        [entry],
        currentHenCount: 9420,
      );
      expect(series.length, 1);
      expect(series.first.count, 9420);
      expect(series.first.deltaFromPrevious, isNull);
    });

    test('aggregates multiple same-day entries to end-of-day count cleanly', () {
      // Firestore returns newest first
      final logs = [
        FlockLedgerEntry(
          id: '3',
          action: 'remove',
          count: 10,
          reason: 'Natural Death',
          loggedBy: 'Staff',
          timestamp: DateTime(2026, 12, 4, 16, 0),
        ),
        FlockLedgerEntry(
          id: '2',
          action: 'add',
          count: 100,
          reason: 'New Batch',
          loggedBy: 'Staff',
          timestamp: DateTime(2026, 12, 4, 9, 0),
        ),
        FlockLedgerEntry(
          id: '1',
          action: 'add',
          count: 500,
          reason: 'New Batch',
          loggedBy: 'Staff',
          timestamp: DateTime(2026, 12, 1, 8, 0),
        ),
      ];

      // Current live count = 590 (500 + 100 - 10)
      final series = FlockSizeChartCard.buildDailySeries(
        logs,
        currentHenCount: 590,
      );

      expect(series.length, 2);
      expect(series[0].date, DateTime(2026, 12, 1));
      expect(series[0].count, 500);
      expect(series[1].date, DateTime(2026, 12, 4));
      expect(series[1].count, 590);
      expect(series[1].deltaFromPrevious, 90);
    });

    test('handles 100+ daily records cleanly', () {
      final base = DateTime(2026, 1, 1);
      final logs = List<FlockLedgerEntry>.generate(120, (i) {
        final idx = 119 - i; // newest first
        return FlockLedgerEntry(
          id: 'id_$idx',
          action: idx % 5 == 0 ? 'remove' : 'add',
          count: idx % 5 == 0 ? 5 : 20,
          reason: 'Routine',
          loggedBy: 'Admin',
          timestamp: base.add(Duration(days: idx)),
        );
      });

      final series = FlockSizeChartCard.buildDailySeries(
        logs,
        currentHenCount: 5000,
      );
      expect(series.length, 120);
      expect(series.last.count, 5000);
      for (int i = 1; i < series.length; i++) {
        expect(series[i].date.isAfter(series[i - 1].date), isTrue);
      }
    });
  });

  group('FlockSizeChartCard Y-axis & Range Filtering', () {
    test('guards flat lines (2 identical records) with non-zero span & interval', () {
      final flat = [
        FlockDailyPoint(date: DateTime(2026, 11, 1), count: 9000),
        FlockDailyPoint(
          date: DateTime(2026, 11, 10),
          count: 9000,
          deltaFromPrevious: 0,
        ),
      ];

      for (final scale in const [0, 1, 10, 100, 1000]) {
        final metrics = FlockSizeChartCard.computeYAxisMetrics(
          points: flat,
          scaleFactor: scale,
        );
        expect(metrics.minY, greaterThanOrEqualTo(0));
        expect(metrics.maxY, greaterThan(metrics.minY));
        expect(metrics.interval, greaterThan(0));
      }
    });

    test('guards 0-count flat line without crashing', () {
      final zeroFlat = [
        FlockDailyPoint(date: DateTime(2026, 11, 1), count: 0),
        FlockDailyPoint(
          date: DateTime(2026, 11, 10),
          count: 0,
          deltaFromPrevious: 0,
        ),
      ];

      final metrics = FlockSizeChartCard.computeYAxisMetrics(
        points: zeroFlat,
        scaleFactor: 0,
      );
      expect(metrics.minY, 0);
      expect(metrics.maxY, greaterThan(0));
      expect(metrics.interval, greaterThan(0));
    });

    test('filters 7D, 30D, 90D, 1Y, All and auto-falls back when sparse', () {
      final ref = DateTime(2026, 12, 5);
      final series = [
        FlockDailyPoint(date: DateTime(2025, 10, 1), count: 4000),
        FlockDailyPoint(date: DateTime(2026, 8, 1), count: 7000),
        FlockDailyPoint(date: DateTime(2026, 12, 2), count: 9420),
      ];

      // Auto-fallback on default 30D when < 2 points in last 30 days
      final fallback = FlockSizeChartCard.filterSeriesByRange(
        fullSeries: series,
        requestedRange: '30D',
        allowAutoFallback: true,
        referenceDate: ref,
      );
      expect(fallback.didAutoFallback, isTrue);
      expect(fallback.effectiveRange, 'All');
      expect(fallback.points.length, 3);

      // Explicit user 30D selection stays strictly filtered
      final strict30 = FlockSizeChartCard.filterSeriesByRange(
        fullSeries: series,
        requestedRange: '30D',
        allowAutoFallback: false,
        referenceDate: ref,
      );
      expect(strict30.didAutoFallback, isFalse);
      expect(strict30.points.length, 1);

      // 1Y includes Aug 2026 and Dec 2026, excludes Oct 2025
      final oneYear = FlockSizeChartCard.filterSeriesByRange(
        fullSeries: series,
        requestedRange: '1Y',
        referenceDate: ref,
      );
      expect(oneYear.points.length, 2);
    });

    test('formats compact Auto & scaled Y-axis ticks cleanly', () {
      expect(FlockSizeChartCard.formatYAxisTick(850, 0), '850');
      expect(FlockSizeChartCard.formatYAxisTick(1200, 0), '1.2k');
      expect(FlockSizeChartCard.formatYAxisTick(10000, 0), '10k');
      expect(FlockSizeChartCard.formatYAxisTick(9.5, 1000), '9.5k');
      expect(FlockSizeChartCard.formatYAxisTick(94, 100), '94');
    });
  });
}
