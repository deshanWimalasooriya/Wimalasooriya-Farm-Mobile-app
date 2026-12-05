import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/equity_models.dart';
import 'package:wimalasooriya_farm/services/equity_service.dart';

void main() {
  group('Quarterly period helpers', () {
    test('quarterForMonth maps all 12 months accurately', () {
      expect(quarterForMonth(1), 1);
      expect(quarterForMonth(2), 1);
      expect(quarterForMonth(3), 1);
      expect(quarterForMonth(4), 2);
      expect(quarterForMonth(5), 2);
      expect(quarterForMonth(6), 2);
      expect(quarterForMonth(7), 3);
      expect(quarterForMonth(8), 3);
      expect(quarterForMonth(9), 3);
      expect(quarterForMonth(10), 4);
      expect(quarterForMonth(11), 4);
      expect(quarterForMonth(12), 4);
    });

    test('quarterKey and coveredMonthsForQuarter produce canonical keys', () {
      expect(quarterKey(2026, 1), '2026-Q1');
      expect(quarterKey(2026, 4), '2026-Q4');
      expect(coveredMonthsForQuarter(2026, 1), ['2026-01', '2026-02', '2026-03']);
      expect(coveredMonthsForQuarter(2026, 2), ['2026-04', '2026-05', '2026-06']);
      expect(coveredMonthsForQuarter(2026, 3), ['2026-07', '2026-08', '2026-09']);
      expect(coveredMonthsForQuarter(2026, 4), ['2026-10', '2026-11', '2026-12']);
    });

    test('quarterDisplayLabel formats readable quarter range', () {
      expect(quarterDisplayLabel(2026, 1), 'Q1 2026 (Jan - Mar)');
      expect(quarterDisplayLabel(2026, 2), 'Q2 2026 (Apr - Jun)');
      expect(quarterDisplayLabel(2026, 3), 'Q3 2026 (Jul - Sep)');
      expect(quarterDisplayLabel(2026, 4), 'Q4 2026 (Oct - Dec)');
    });
  });

  group('MonthlyProfitLog & ShareholderMonthlyDividend parsing', () {
    test('MonthlyProfitLog.fromMap parses legacy monthly doc with defaults', () {
      final log = MonthlyProfitLog.fromMap({
        'year': 2026,
        'month': 3,
        'periodLabel': 'March 2026',
        'systemCalculatedRevenue': 500000,
        'systemCalculatedExpenses': 200000,
        'systemCalculatedProfit': 300000,
        'confirmedProfit': 300000,
        'totalAllocatedInvestorPayout': 60000,
        'status': 'confirmed',
      }, '2026-03');

      expect(log.monthKey, '2026-03');
      expect(log.isConfirmed, isTrue);
      expect(log.isQuarterly, isFalse);
      expect(log.periodType, 'monthly');
      expect(log.coveredMonths, isEmpty);
      expect(log.totalProfit, 300000);
      expect(log.dividendPool, 60000);
    });

    test('MonthlyProfitLog.fromMap parses quarterly payout doc cleanly', () {
      final log = MonthlyProfitLog.fromMap({
        'monthKey': '2026-Q1',
        'period': '2026-Q1',
        'periodType': 'quarterly',
        'quarter': 1,
        'coveredMonths': ['2026-01', '2026-02', '2026-03'],
        'year': 2026,
        'month': 3,
        'periodLabel': 'Q1 2026 (Jan - Mar)',
        'confirmedProfit': 900000,
        'totalProfit': 900000,
        'dividendPool': 180000,
        'totalAllocatedInvestorPayout': 180000,
        'status': 'confirmed',
      }, '2026-Q1');

      expect(log.monthKey, '2026-Q1');
      expect(log.period, '2026-Q1');
      expect(log.periodType, 'quarterly');
      expect(log.quarter, 1);
      expect(log.coveredMonths, ['2026-01', '2026-02', '2026-03']);
      expect(log.totalProfit, 900000);
      expect(log.dividendPool, 180000);
      expect(log.isConfirmed, isTrue);
    });

    test('ShareholderMonthlyDividend.fromMap parses quarterly metadata safely', () {
      final div = ShareholderMonthlyDividend.fromMap({
        'monthKey': '2026-Q2',
        'period': '2026-Q2',
        'periodType': 'quarterly',
        'quarter': 2,
        'coveredMonths': ['2026-04', '2026-05', '2026-06'],
        'year': 2026,
        'periodLabel': 'Q2 2026 (Apr - Jun)',
        'shareholderUid': 'uid123',
        'shareholderName': 'Investor A',
        'sharesSnapshot': 250,
        'ownershipPctSnapshot': 2.5,
        'confirmedMonthlyProfitSnapshot': 400000,
        'dividendAmountLkr': 10000,
        'payoutStatus': 'unpaid',
      }, '2026-Q2_uid123');

      expect(div.period, '2026-Q2');
      expect(div.periodType, 'quarterly');
      expect(div.quarter, 2);
      expect(div.coveredMonths, ['2026-04', '2026-05', '2026-06']);
      expect(div.dividendAmountLkr, 10000);
      expect(div.isPaid, isFalse);
    });
  });

  group('Duplicate payout lock & proportional formula', () {
    test('findLockingRecordForQuarter locks when quarterly log exists', () {
      const qLog = MonthlyProfitLog(
        monthKey: '2026-Q1',
        year: 2026,
        month: 3,
        periodLabel: 'Q1 2026 (Jan - Mar)',
        systemCalculatedRevenue: 1000,
        systemCalculatedExpenses: 200,
        systemCalculatedProfit: 800,
        confirmedProfit: 800,
        companyValuationSnapshot: 1000000,
        investorPoolPercentSnapshot: 30,
        investorPoolLimitSnapshot: 3000,
        totalAllocatedInvestorPayout: 240,
        status: 'confirmed',
        period: '2026-Q1',
        periodType: 'quarterly',
        quarter: 1,
        coveredMonths: ['2026-01', '2026-02', '2026-03'],
      );

      expect(
        EquityService.findLockingRecordForQuarter(
          logs: const [qLog],
          year: 2026,
          quarter: 1,
        ),
        isNotNull,
      );
      expect(
        EquityService.findLockingRecordForQuarter(
          logs: const [qLog],
          year: 2026,
          quarter: 2,
        ),
        isNull,
      );
    });

    test('findLockingRecordForQuarter locks when any month in quarter was paid', () {
      const legacyFeb = MonthlyProfitLog(
        monthKey: '2026-02',
        year: 2026,
        month: 2,
        periodLabel: 'February 2026',
        systemCalculatedRevenue: 500,
        systemCalculatedExpenses: 100,
        systemCalculatedProfit: 400,
        confirmedProfit: 400,
        companyValuationSnapshot: 1000000,
        investorPoolPercentSnapshot: 30,
        investorPoolLimitSnapshot: 3000,
        totalAllocatedInvestorPayout: 120,
        status: 'confirmed',
      );
      const draftQ2 = MonthlyProfitLog(
        monthKey: '2026-Q2',
        year: 2026,
        month: 6,
        periodLabel: 'Q2 2026 (Apr - Jun)',
        systemCalculatedRevenue: 500,
        systemCalculatedExpenses: 100,
        systemCalculatedProfit: 400,
        confirmedProfit: 400,
        companyValuationSnapshot: 1000000,
        investorPoolPercentSnapshot: 30,
        investorPoolLimitSnapshot: 3000,
        totalAllocatedInvestorPayout: 120,
        status: 'draft',
        periodType: 'quarterly',
        quarter: 2,
        coveredMonths: ['2026-04', '2026-05', '2026-06'],
      );

      expect(
        EquityService.findLockingRecordForQuarter(
          logs: const [legacyFeb, draftQ2],
          year: 2026,
          quarter: 1,
        )?.monthKey,
        '2026-02',
      );
      expect(
        EquityService.findLockingRecordForQuarter(
          logs: const [legacyFeb, draftQ2],
          year: 2026,
          quarter: 2,
        ),
        isNull,
      );
    });

    test('findLockingRecordForMonth locks month via quarterly coveredMonths', () {
      const q3 = MonthlyProfitLog(
        monthKey: '2026-Q3',
        year: 2026,
        month: 9,
        periodLabel: 'Q3 2026 (Jul - Sep)',
        systemCalculatedRevenue: 1200,
        systemCalculatedExpenses: 200,
        systemCalculatedProfit: 1000,
        confirmedProfit: 1000,
        companyValuationSnapshot: 1000000,
        investorPoolPercentSnapshot: 30,
        investorPoolLimitSnapshot: 3000,
        totalAllocatedInvestorPayout: 300,
        status: 'confirmed',
        period: '2026-Q3',
        periodType: 'quarterly',
        quarter: 3,
        coveredMonths: ['2026-07', '2026-08', '2026-09'],
      );

      expect(
        EquityService.findLockingRecordForMonth(
          logs: const [q3],
          year: 2026,
          month: 7,
        )?.monthKey,
        '2026-Q3',
      );
      expect(
        EquityService.findLockingRecordForMonth(
          logs: const [q3],
          year: 2026,
          month: 8,
        )?.monthKey,
        '2026-Q3',
      );
      expect(
        EquityService.findLockingRecordForMonth(
          logs: const [q3],
          year: 2026,
          month: 6,
        ),
        isNull,
      );
    });

    test('proportional dividend retains unallocated pool and blocks <= 0 profit', () {
      final positive = EquityService.calculateProportionalMonthlyDividend(
        confirmedMonthlyProfit: 1000000,
        investorPoolPercent: 30.0,
        sharesOwned: 500,
        investorPoolLimit: 3000,
      );
      // 1,000,000 * 0.30 * (500 / 3000) = 50,000
      expect(positive, closeTo(50000.0, 0.001));

      expect(
        EquityService.calculateProportionalMonthlyDividend(
          confirmedMonthlyProfit: 0,
          investorPoolPercent: 30.0,
          sharesOwned: 500,
          investorPoolLimit: 3000,
        ),
        0.0,
      );
      expect(
        EquityService.calculateProportionalMonthlyDividend(
          confirmedMonthlyProfit: -25000,
          investorPoolPercent: 30.0,
          sharesOwned: 500,
          investorPoolLimit: 3000,
        ),
        0.0,
      );
    });
  });
}
