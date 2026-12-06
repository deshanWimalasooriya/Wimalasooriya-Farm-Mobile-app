import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? parseEquityDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}

class EquityConfig {
  final double companyValuationLkr;
  final double investorPoolPercent;
  final double sharePriceLkr;
  final int totalShares;
  final int founderShares;
  final int investorPoolLimit;
  final int allocatedInvestorShares;
  final int maxShareholders;
  final int activeShareholderCount;
  final double minDividendPayoutLkr;
  final DateTime? updatedAt;

  const EquityConfig({
    this.companyValuationLkr = 5000000.0,
    this.investorPoolPercent = 20.0,
    this.sharePriceLkr = 100.0,
    this.totalShares = 50000,
    this.founderShares = 40000,
    this.investorPoolLimit = 10000,
    this.allocatedInvestorShares = 0,
    this.maxShareholders = 49,
    this.activeShareholderCount = 0,
    this.minDividendPayoutLkr = 5000.0,
    this.updatedAt,
  });

  int get availableInvestorShares =>
      (investorPoolLimit - allocatedInvestorShares).clamp(0, investorPoolLimit);

  double get investorPoolUtilizationPercent =>
      investorPoolLimit > 0 ? (allocatedInvestorShares / investorPoolLimit) * 100.0 : 0.0;

  double get founderPercent => (100.0 - investorPoolPercent).clamp(0.0, 100.0);

  double get capitalRaisedLkr => allocatedInvestorShares * sharePriceLkr;

  double get maxCapitalTargetLkr => investorPoolLimit * sharePriceLkr;

  factory EquityConfig.fromMap(Map<String, dynamic> data) {
    final sharePrice = (data['sharePriceLkr'] as num?)?.toDouble() ?? 100.0;
    final valuation = (data['companyValuationLkr'] as num?)?.toDouble() ??
        (((data['totalShares'] as num?)?.toInt() ?? 50000) * sharePrice);
    final poolPct = (data['investorPoolPercent'] as num?)?.toDouble() ?? 20.0;
    final derivedTotal = (data['totalShares'] as num?)?.toInt() ??
        (sharePrice > 0 ? (valuation / sharePrice).round() : 50000);
    final derivedPoolLimit = (data['investorPoolLimit'] as num?)?.toInt() ??
        (derivedTotal * (poolPct / 100.0)).round();
    final derivedFounder = (data['founderShares'] as num?)?.toInt() ??
        (derivedTotal - derivedPoolLimit);

    return EquityConfig(
      companyValuationLkr: valuation,
      investorPoolPercent: poolPct,
      sharePriceLkr: sharePrice,
      totalShares: derivedTotal,
      founderShares: derivedFounder,
      investorPoolLimit: derivedPoolLimit,
      allocatedInvestorShares: (data['allocatedInvestorShares'] as num?)?.toInt() ?? 0,
      maxShareholders: (data['maxShareholders'] as num?)?.toInt() ?? 49,
      activeShareholderCount: (data['activeShareholderCount'] as num?)?.toInt() ?? 0,
      minDividendPayoutLkr: (data['minDividendPayoutLkr'] as num?)?.toDouble() ?? 5000.0,
      updatedAt: parseEquityDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'companyValuationLkr': companyValuationLkr,
      'investorPoolPercent': investorPoolPercent,
      'sharePriceLkr': sharePriceLkr,
      'totalShares': totalShares,
      'founderShares': founderShares,
      'investorPoolLimit': investorPoolLimit,
      'allocatedInvestorShares': allocatedInvestorShares,
      'maxShareholders': maxShareholders,
      'activeShareholderCount': activeShareholderCount,
      'minDividendPayoutLkr': minDividendPayoutLkr,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class ShareholderProfile {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String nic;
  final String bankName;
  final String bankBranch;
  final String accountNumber;
  final String accountHolderName;
  final int sharesOwned;
  final double totalInvestedLkr;
  final String certificateNo;
  final String status; // 'active' | 'exited'
  final double unpaidDividendBalanceLkr;
  final double totalDividendsEarnedLkr;
  final double totalDividendsPaidLkr;
  final DateTime? joinedAt;
  final DateTime? updatedAt;

  const ShareholderProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.nic = '',
    this.bankName = '',
    this.bankBranch = '',
    this.accountNumber = '',
    this.accountHolderName = '',
    this.sharesOwned = 0,
    this.totalInvestedLkr = 0.0,
    this.certificateNo = '',
    this.status = 'active',
    this.unpaidDividendBalanceLkr = 0.0,
    this.totalDividendsEarnedLkr = 0.0,
    this.totalDividendsPaidLkr = 0.0,
    this.joinedAt,
    this.updatedAt,
  });

  double ownershipPercentage([int totalShares = 50000]) {
    if (totalShares <= 0) return 0.0;
    return (sharesOwned / totalShares) * 100.0;
  }

  bool get isActive => status == 'active';

  bool isEligibleForYearEndPayout([double minLkr = 5000.0]) =>
      unpaidDividendBalanceLkr >= minLkr;

  factory ShareholderProfile.fromMap(Map<String, dynamic> data, String id) {
    return ShareholderProfile(
      uid: (data['uid'] ?? id).toString(),
      name: (data['name'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      phone: (data['phone'] ?? '').toString(),
      nic: (data['nic'] ?? '').toString(),
      bankName: (data['bankName'] ?? '').toString(),
      bankBranch: (data['bankBranch'] ?? '').toString(),
      accountNumber: (data['accountNumber'] ?? '').toString(),
      accountHolderName: (data['accountHolderName'] ?? '').toString(),
      sharesOwned: (data['sharesOwned'] as num?)?.toInt() ?? 0,
      totalInvestedLkr: (data['totalInvestedLkr'] as num?)?.toDouble() ?? 0.0,
      certificateNo: (data['certificateNo'] ?? '').toString(),
      status: (data['status'] ?? 'active').toString(),
      unpaidDividendBalanceLkr:
          (data['unpaidDividendBalanceLkr'] as num?)?.toDouble() ?? 0.0,
      totalDividendsEarnedLkr:
          (data['totalDividendsEarnedLkr'] as num?)?.toDouble() ?? 0.0,
      totalDividendsPaidLkr:
          (data['totalDividendsPaidLkr'] as num?)?.toDouble() ?? 0.0,
      joinedAt: parseEquityDateTime(data['joinedAt']),
      updatedAt: parseEquityDateTime(data['updatedAt']),
    );
  }
}

class ShareTransaction {
  final String id;
  final String type; // 'issue' | 'buyback' | 'transfer' | 'shareholder_deleted'
  final String shareholderUid;
  final String shareholderName;
  final int shares;
  final double pricePerShare;
  final double totalValueLkr;
  final String certificateRef;
  final String notes;
  final String performedBy;
  final DateTime? timestamp;

  const ShareTransaction({
    required this.id,
    required this.type,
    required this.shareholderUid,
    required this.shareholderName,
    required this.shares,
    required this.pricePerShare,
    required this.totalValueLkr,
    this.certificateRef = '',
    this.notes = '',
    this.performedBy = '',
    this.timestamp,
  });

  factory ShareTransaction.fromMap(Map<String, dynamic> data, String id) {
    return ShareTransaction(
      id: id,
      type: (data['type'] ?? 'issue').toString(),
      shareholderUid: (data['shareholderUid'] ?? '').toString(),
      shareholderName: (data['shareholderName'] ?? '').toString(),
      shares: (data['shares'] as num?)?.toInt() ?? 0,
      pricePerShare: (data['pricePerShare'] as num?)?.toDouble() ?? 100.0,
      totalValueLkr: (data['totalValueLkr'] as num?)?.toDouble() ?? 0.0,
      certificateRef: (data['certificateRef'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      performedBy: (data['performedBy'] ?? '').toString(),
      timestamp: parseEquityDateTime(data['timestamp']),
    );
  }
}

int quarterForMonth(int month) => ((month - 1) ~/ 3) + 1;

String quarterKey(int year, int quarter) => '$year-Q$quarter';

List<String> coveredMonthsForQuarter(int year, int quarter) {
  final startMonth = (quarter - 1) * 3 + 1;
  return List.generate(3, (i) {
    final m = startMonth + i;
    return '$year-${m.toString().padLeft(2, '0')}';
  });
}

String quarterRangeLabel(int quarter) {
  switch (quarter) {
    case 1:
      return 'Jan - Mar';
    case 2:
      return 'Apr - Jun';
    case 3:
      return 'Jul - Sep';
    case 4:
      return 'Oct - Dec';
    default:
      return '';
  }
}

String quarterDisplayLabel(int year, int quarter) =>
    'Q$quarter $year (${quarterRangeLabel(quarter)})';

class MonthlyProfitLog {
  final String monthKey;
  final int year;
  final int month;
  final String periodLabel;
  final double systemCalculatedRevenue;
  final double systemCalculatedExpenses;
  final double systemCalculatedProfit;
  final double confirmedProfit;
  final String adjustmentReason;
  final double companyValuationSnapshot;
  final double investorPoolPercentSnapshot;
  final int investorPoolLimitSnapshot;
  final double totalAllocatedInvestorPayout;
  final String status; // 'draft' | 'confirmed'
  final String confirmedBy;
  final DateTime? confirmedAt;

  // Quarterly fields (null-safe defaults for legacy monthly docs)
  final String period;
  final String periodType; // 'quarterly' | 'monthly'
  final int? quarter;
  final List<String> coveredMonths;
  final DateTime? paidAt;
  final double totalProfit;
  final double dividendPool;

  const MonthlyProfitLog({
    required this.monthKey,
    required this.year,
    required this.month,
    required this.periodLabel,
    required this.systemCalculatedRevenue,
    required this.systemCalculatedExpenses,
    required this.systemCalculatedProfit,
    required this.confirmedProfit,
    this.adjustmentReason = '',
    required this.companyValuationSnapshot,
    required this.investorPoolPercentSnapshot,
    required this.investorPoolLimitSnapshot,
    required this.totalAllocatedInvestorPayout,
    this.status = 'confirmed',
    this.confirmedBy = '',
    this.confirmedAt,
    this.period = '',
    this.periodType = 'monthly',
    this.quarter,
    this.coveredMonths = const [],
    this.paidAt,
    double? totalProfit,
    double? dividendPool,
  })  : totalProfit = totalProfit ?? confirmedProfit,
        dividendPool = dividendPool ?? totalAllocatedInvestorPayout;

  bool get isConfirmed => status == 'confirmed';
  bool get isQuarterly =>
      periodType == 'quarterly' || quarter != null || monthKey.contains('-Q');

  String get effectivePeriodKey => period.isNotEmpty ? period : monthKey;

  DateTime? get effectivePaidDate => paidAt ?? confirmedAt;

  factory MonthlyProfitLog.fromMap(Map<String, dynamic> data, String id) {
    final key = (data['monthKey'] ?? data['period'] ?? id).toString();
    final confProfit = (data['confirmedProfit'] as num?)?.toDouble() ?? 0.0;
    final allocatedPool =
        (data['totalAllocatedInvestorPayout'] as num?)?.toDouble() ?? 0.0;
    final rawCovered = data['coveredMonths'];
    final covered = rawCovered is List
        ? rawCovered.map((e) => e.toString()).toList()
        : <String>[];
    final parsedQuarter = (data['quarter'] as num?)?.toInt();
    final rawPeriodType = (data['periodType'] ?? '').toString();
    final resolvedType = rawPeriodType.isNotEmpty
        ? rawPeriodType
        : (parsedQuarter != null || key.contains('-Q') ? 'quarterly' : 'monthly');

    return MonthlyProfitLog(
      monthKey: key,
      year: (data['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (data['month'] as num?)?.toInt() ??
          (parsedQuarter != null ? ((parsedQuarter - 1) * 3 + 1) : 1),
      periodLabel: (data['periodLabel'] ?? id).toString(),
      systemCalculatedRevenue:
          (data['systemCalculatedRevenue'] as num?)?.toDouble() ?? 0.0,
      systemCalculatedExpenses:
          (data['systemCalculatedExpenses'] as num?)?.toDouble() ?? 0.0,
      systemCalculatedProfit:
          (data['systemCalculatedProfit'] as num?)?.toDouble() ?? 0.0,
      confirmedProfit: confProfit,
      adjustmentReason: (data['adjustmentReason'] ?? '').toString(),
      companyValuationSnapshot:
          (data['companyValuationSnapshot'] as num?)?.toDouble() ?? 5000000.0,
      investorPoolPercentSnapshot:
          (data['investorPoolPercentSnapshot'] as num?)?.toDouble() ?? 20.0,
      investorPoolLimitSnapshot:
          (data['investorPoolLimitSnapshot'] as num?)?.toInt() ?? 10000,
      totalAllocatedInvestorPayout: allocatedPool,
      status: (data['status'] ?? 'confirmed').toString(),
      confirmedBy: (data['confirmedBy'] ?? '').toString(),
      confirmedAt: parseEquityDateTime(data['confirmedAt']),
      period: (data['period'] ?? key).toString(),
      periodType: resolvedType,
      quarter: parsedQuarter,
      coveredMonths: covered,
      paidAt: parseEquityDateTime(data['paidAt']),
      totalProfit: (data['totalProfit'] as num?)?.toDouble() ?? confProfit,
      dividendPool: (data['dividendPool'] as num?)?.toDouble() ?? allocatedPool,
    );
  }
}

class ShareholderMonthlyDividend {
  final String id;
  final String monthKey;
  final int year;
  final String periodLabel;
  final String shareholderUid;
  final String shareholderName;
  final int sharesSnapshot;
  final double ownershipPctSnapshot;
  final double confirmedMonthlyProfitSnapshot;
  final double dividendAmountLkr;
  final String payoutStatus; // 'unpaid' | 'paid'
  final String? settlementId;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final String? period;
  final String? periodType;
  final int? quarter;
  final List<String> coveredMonths;

  const ShareholderMonthlyDividend({
    required this.id,
    required this.monthKey,
    required this.year,
    required this.periodLabel,
    required this.shareholderUid,
    required this.shareholderName,
    required this.sharesSnapshot,
    required this.ownershipPctSnapshot,
    required this.confirmedMonthlyProfitSnapshot,
    required this.dividendAmountLkr,
    this.payoutStatus = 'unpaid',
    this.settlementId,
    this.createdAt,
    this.paidAt,
    this.period,
    this.periodType,
    this.quarter,
    this.coveredMonths = const [],
  });

  bool get isPaid => payoutStatus == 'paid';

  factory ShareholderMonthlyDividend.fromMap(
    Map<String, dynamic> data,
    String id,
  ) {
    final rawCovered = data['coveredMonths'];
    final covered = rawCovered is List
        ? rawCovered.map((e) => e.toString()).toList()
        : <String>[];

    return ShareholderMonthlyDividend(
      id: id,
      monthKey: (data['monthKey'] ?? data['period'] ?? '').toString(),
      year: (data['year'] as num?)?.toInt() ?? DateTime.now().year,
      periodLabel: (data['periodLabel'] ?? '').toString(),
      shareholderUid: (data['shareholderUid'] ?? '').toString(),
      shareholderName: (data['shareholderName'] ?? '').toString(),
      sharesSnapshot: (data['sharesSnapshot'] as num?)?.toInt() ?? 0,
      ownershipPctSnapshot:
          (data['ownershipPctSnapshot'] as num?)?.toDouble() ?? 0.0,
      confirmedMonthlyProfitSnapshot:
          (data['confirmedMonthlyProfitSnapshot'] as num?)?.toDouble() ?? 0.0,
      dividendAmountLkr:
          (data['dividendAmountLkr'] as num?)?.toDouble() ?? 0.0,
      payoutStatus: (data['payoutStatus'] ?? 'unpaid').toString(),
      settlementId: data['settlementId']?.toString(),
      createdAt: parseEquityDateTime(data['createdAt']),
      paidAt: parseEquityDateTime(data['paidAt']),
      period: data['period']?.toString(),
      periodType: data['periodType']?.toString(),
      quarter: (data['quarter'] as num?)?.toInt(),
      coveredMonths: covered,
    );
  }
}

class QuarterlyMonthBreakdown {
  final int year;
  final int month;
  final String monthKey;
  final String monthLabel;
  final double revenue;
  final double expenses;

  const QuarterlyMonthBreakdown({
    required this.year,
    required this.month,
    required this.monthKey,
    required this.monthLabel,
    required this.revenue,
    required this.expenses,
  });

  double get netProfit => revenue - expenses;
}

class QuarterlyLedgerCalculation {
  final int year;
  final int quarter;
  final List<QuarterlyMonthBreakdown> months;
  final double totalRevenue;
  final double totalExpenses;

  const QuarterlyLedgerCalculation({
    required this.year,
    required this.quarter,
    required this.months,
    required this.totalRevenue,
    required this.totalExpenses,
  });

  double get netProfit => totalRevenue - totalExpenses;
}

class DividendSettlement {
  final String id;
  final String shareholderUid;
  final String shareholderName;
  final int fiscalYear;
  final double amountPaidLkr;
  final List<String> includedMonthKeys;
  final String bankName;
  final String bankBranch;
  final String accountNumber;
  final String accountHolderName;
  final String paymentReference;
  final String notes;
  final String paidBy;
  final DateTime? paidAt;

  const DividendSettlement({
    required this.id,
    required this.shareholderUid,
    required this.shareholderName,
    required this.fiscalYear,
    required this.amountPaidLkr,
    required this.includedMonthKeys,
    this.bankName = '',
    this.bankBranch = '',
    this.accountNumber = '',
    this.accountHolderName = '',
    this.paymentReference = '',
    this.notes = '',
    this.paidBy = '',
    this.paidAt,
  });

  factory DividendSettlement.fromMap(Map<String, dynamic> data, String id) {
    final rawKeys = data['includedMonthKeys'];
    final keys = rawKeys is List
        ? rawKeys.map((e) => e.toString()).toList()
        : <String>[];
    return DividendSettlement(
      id: id,
      shareholderUid: (data['shareholderUid'] ?? '').toString(),
      shareholderName: (data['shareholderName'] ?? '').toString(),
      fiscalYear: (data['fiscalYear'] as num?)?.toInt() ?? DateTime.now().year,
      amountPaidLkr: (data['amountPaidLkr'] as num?)?.toDouble() ?? 0.0,
      includedMonthKeys: keys,
      bankName: (data['bankName'] ?? '').toString(),
      bankBranch: (data['bankBranch'] ?? '').toString(),
      accountNumber: (data['accountNumber'] ?? '').toString(),
      accountHolderName: (data['accountHolderName'] ?? '').toString(),
      paymentReference: (data['paymentReference'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      paidBy: (data['paidBy'] ?? '').toString(),
      paidAt: parseEquityDateTime(data['paidAt']),
    );
  }
}

class DividendCycle {
  final String id;
  final String periodLabel;
  final DateTime? startDate;
  final DateTime? endDate;
  final double grossRevenue;
  final double operatingExpenses;
  final double directorSalary;
  final double retainedReserve;
  final double taxAndAuditProvision;
  final double distributableProfit;
  final double investorPoolPercent;
  final double investorPoolPayout;
  final double dividendPerShare;
  final String status; // 'declared' | 'completed'
  final DateTime? declaredAt;
  final String declaredBy;

  const DividendCycle({
    required this.id,
    required this.periodLabel,
    this.startDate,
    this.endDate,
    required this.grossRevenue,
    required this.operatingExpenses,
    required this.directorSalary,
    required this.retainedReserve,
    required this.taxAndAuditProvision,
    required this.distributableProfit,
    this.investorPoolPercent = 20.0,
    required this.investorPoolPayout,
    required this.dividendPerShare,
    this.status = 'declared',
    this.declaredAt,
    this.declaredBy = '',
  });

  factory DividendCycle.fromMap(Map<String, dynamic> data, String id) {
    return DividendCycle(
      id: id,
      periodLabel: (data['periodLabel'] ?? id).toString(),
      startDate: parseEquityDateTime(data['startDate']),
      endDate: parseEquityDateTime(data['endDate']),
      grossRevenue: (data['grossRevenue'] as num?)?.toDouble() ?? 0.0,
      operatingExpenses: (data['operatingExpenses'] as num?)?.toDouble() ?? 0.0,
      directorSalary: (data['directorSalary'] as num?)?.toDouble() ?? 0.0,
      retainedReserve: (data['retainedReserve'] as num?)?.toDouble() ?? 0.0,
      taxAndAuditProvision: (data['taxAndAuditProvision'] as num?)?.toDouble() ?? 0.0,
      distributableProfit: (data['distributableProfit'] as num?)?.toDouble() ?? 0.0,
      investorPoolPercent: (data['investorPoolPercent'] as num?)?.toDouble() ?? 20.0,
      investorPoolPayout: (data['investorPoolPayout'] as num?)?.toDouble() ?? 0.0,
      dividendPerShare: (data['dividendPerShare'] as num?)?.toDouble() ?? 0.0,
      status: (data['status'] ?? 'declared').toString(),
      declaredAt: parseEquityDateTime(data['declaredAt']),
      declaredBy: (data['declaredBy'] ?? '').toString(),
    );
  }
}

class DividendPayout {
  final String id;
  final String cycleId;
  final String periodLabel;
  final String shareholderUid;
  final String shareholderName;
  final int sharesSnapshot;
  final double ownershipPct;
  final double payoutAmountLkr;
  final String status; // 'pending' | 'paid'
  final String paymentReference;
  final DateTime? paidAt;

  const DividendPayout({
    required this.id,
    required this.cycleId,
    required this.periodLabel,
    required this.shareholderUid,
    required this.shareholderName,
    required this.sharesSnapshot,
    required this.ownershipPct,
    required this.payoutAmountLkr,
    this.status = 'pending',
    this.paymentReference = '',
    this.paidAt,
  });

  bool get isPaid => status == 'paid';

  factory DividendPayout.fromMap(Map<String, dynamic> data, String id) {
    return DividendPayout(
      id: id,
      cycleId: (data['cycleId'] ?? '').toString(),
      periodLabel: (data['periodLabel'] ?? '').toString(),
      shareholderUid: (data['shareholderUid'] ?? '').toString(),
      shareholderName: (data['shareholderName'] ?? '').toString(),
      sharesSnapshot: (data['sharesSnapshot'] as num?)?.toInt() ?? 0,
      ownershipPct: (data['ownershipPct'] as num?)?.toDouble() ?? 0.0,
      payoutAmountLkr: (data['payoutAmountLkr'] as num?)?.toDouble() ?? 0.0,
      status: (data['status'] ?? 'pending').toString(),
      paymentReference: (data['paymentReference'] ?? '').toString(),
      paidAt: parseEquityDateTime(data['paidAt']),
    );
  }
}

class ShareRequest {
  final String id;
  final String shareholderUid;
  final String shareholderName;
  final String requestType; // 'buy_more' | 'buyback_exit'
  final int requestedShares;
  final double estimatedValueLkr;
  final String note;
  final String status; // 'pending' | 'approved' | 'rejected'
  final String adminResponseNote;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  const ShareRequest({
    required this.id,
    required this.shareholderUid,
    required this.shareholderName,
    required this.requestType,
    required this.requestedShares,
    required this.estimatedValueLkr,
    this.note = '',
    this.status = 'pending',
    this.adminResponseNote = '',
    this.createdAt,
    this.resolvedAt,
  });

  bool get isPending => status == 'pending';
  bool get isBuyMore => requestType == 'buy_more';

  factory ShareRequest.fromMap(Map<String, dynamic> data, String id) {
    return ShareRequest(
      id: id,
      shareholderUid: (data['shareholderUid'] ?? '').toString(),
      shareholderName: (data['shareholderName'] ?? '').toString(),
      requestType: (data['requestType'] ?? 'buy_more').toString(),
      requestedShares: (data['requestedShares'] as num?)?.toInt() ?? 0,
      estimatedValueLkr: (data['estimatedValueLkr'] as num?)?.toDouble() ?? 0.0,
      note: (data['note'] ?? '').toString(),
      status: (data['status'] ?? 'pending').toString(),
      adminResponseNote: (data['adminResponseNote'] ?? '').toString(),
      createdAt: parseEquityDateTime(data['createdAt']),
      resolvedAt: parseEquityDateTime(data['resolvedAt']),
    );
  }
}

class CycleFinancialCalculation {
  final double grossRevenue;
  final double operatingExpenses;
  final int eggYield;

  const CycleFinancialCalculation({
    required this.grossRevenue,
    required this.operatingExpenses,
    this.eggYield = 0,
  });

  double get netProfit => grossRevenue - operatingExpenses;
}

class PendingShareholderSignup {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String nic;
  final String status; // 'pending' | 'active' | 'rejected' | ''
  final DateTime? createdAt;

  const PendingShareholderSignup({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.nic = '',
    this.status = 'pending',
    this.createdAt,
  });

  factory PendingShareholderSignup.fromMap(
    Map<String, dynamic> data,
    String id,
  ) {
    return PendingShareholderSignup(
      uid: (data['uid'] ?? id).toString(),
      name: (data['name'] ?? '').toString().trim(),
      email: (data['email'] ?? '').toString().trim(),
      phone: (data['phone'] ?? '').toString().trim(),
      nic: (data['nic'] ?? '').toString().trim(),
      status: (data['status'] ?? '').toString().trim().toLowerCase(),
      createdAt: parseEquityDateTime(data['createdAt']),
    );
  }
}

/// Filters and sorts self-registered shareholder accounts in Dart so
/// Firestore only needs a single-field `.where('role', isEqualTo: 'shareholder')`
/// query with no composite index.
List<PendingShareholderSignup> filterAndSortPendingShareholders({
  required Iterable<PendingShareholderSignup> candidates,
  required Set<String> activeShareholderUids,
}) {
  final filtered = candidates.where((c) {
    if (c.uid.trim().isEmpty) return false;
    if (activeShareholderUids.contains(c.uid)) return false;
    final st = c.status;
    if (st == 'rejected' || st == 'active' || st == 'approved') {
      return false;
    }
    return st == 'pending' || st.isEmpty;
  }).toList();

  filtered.sort((a, b) {
    final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bTime.compareTo(aTime);
  });
  return filtered;
}
