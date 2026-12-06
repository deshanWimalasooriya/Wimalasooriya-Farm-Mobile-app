import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';
import '../models/equity_models.dart';
import '../providers/farm_providers.dart';
import '../services/equity_service.dart';
import '../services/shareholder_report_service.dart';
import '../utils/app_snackbar.dart';

class ShareholdersScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  final int? initialYear;
  final int? initialQuarter;

  const ShareholdersScreen({
    super.key,
    this.initialTabIndex = 0,
    this.initialYear,
    this.initialQuarter,
  });

  @override
  ConsumerState<ShareholdersScreen> createState() => _ShareholdersScreenState();
}

class _ShareholdersScreenState extends ConsumerState<ShareholdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _ledgerFilter = 'All';

  // Quarterly Profit Workflow State
  late int _selectedYear;
  late int _selectedQuarter;
  List<QuarterlyMonthBreakdown> _monthBreakdowns = const [];
  double _systemRevenue = 0.0;
  double _systemExpenses = 0.0;
  bool _isLoadingQuarterLedger = false;
  bool _isConfirmingProfit = false;
  final _confirmedProfitCtrl = TextEditingController(text: '0.00');
  final _adjustmentReasonCtrl = TextEditingController();

  final _lkrFmt = NumberFormat('#,##0.00');
  final _lkrCompactFmt = NumberFormat('#,##0');
  final _intFmt = NumberFormat('#,##0');
  final _dateFmt = DateFormat('MMM dd, yyyy');
  final _dateTimeFmt = DateFormat('MMM dd, yyyy • hh:mm a');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = widget.initialYear ?? now.year;
    final initQ = widget.initialQuarter;
    _selectedQuarter = (initQ != null && initQ >= 1 && initQ <= 4)
        ? initQ
        : quarterForMonth(now.month);
    final safeTabIndex = widget.initialTabIndex.clamp(0, 3);
    _tabController =
        TabController(length: 4, vsync: this, initialIndex: safeTabIndex);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final equityService = ref.read(equityServiceProvider);
      equityService.ensureEquityConfigInitialized();
      equityService.syncShareholderSummary();
      _loadSelectedQuarterLedger();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _confirmedProfitCtrl.dispose();
    _adjustmentReasonCtrl.dispose();
    super.dispose();
  }

  bool _isAdminRole(String role) => role.toLowerCase().contains('admin');

  String get _selectedQuarterKey => quarterKey(_selectedYear, _selectedQuarter);

  String get _selectedPeriodLabel =>
      quarterDisplayLabel(_selectedYear, _selectedQuarter);

  Future<void> _loadSelectedQuarterLedger() async {
    setState(() => _isLoadingQuarterLedger = true);
    try {
      final calc = await ref
          .read(equityServiceProvider)
          .calculateQuarterlyLedger(_selectedYear, _selectedQuarter);
      if (!mounted) return;
      setState(() {
        _monthBreakdowns = calc.months;
        _systemRevenue = calc.totalRevenue;
        _systemExpenses = calc.totalExpenses;
        _confirmedProfitCtrl.text = calc.netProfit.toStringAsFixed(2);
      });
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Error reading quarterly ledger: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoadingQuarterLedger = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final userRole = userAsync.value?.role ?? '';
    if (userAsync.hasValue && !_isAdminRole(userRole)) {
      return Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
        appBar: AppBar(title: const Text('Shareholders & Equity')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCardSurface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.darkRed.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline_rounded,
                      size: 52, color: AppColors.darkRed),
                  const SizedBox(height: 16),
                  Text(
                    'Restricted Area — Admin Only',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.lightNavy,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Equity settings, monthly profit confirmations, and shareholder records are restricted to Company Administrators.',
                    style: TextStyle(
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Go Back'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final equityConfig =
        ref.watch(equityConfigStreamProvider).value ?? const EquityConfig();
    final holders = ref.watch(shareholdersStreamProvider).value ?? [];
    final profitLogs = ref.watch(monthlyProfitLogsStreamProvider).value ?? [];
    final requestsAsync = ref.watch(shareRequestsStreamProvider);
    final pendingReqCount =
        (requestsAsync.value ?? []).where((r) => r.isPending).length;
    final pendingSignupsRaw =
        ref.watch(pendingShareholdersStreamProvider).value ?? const [];
    final activeHolderUids =
        holders.where((h) => h.isActive).map((h) => h.uid).toSet();
    final pendingSignupCount = filterAndSortPendingShareholders(
      candidates: pendingSignupsRaw,
      activeShareholderUids: activeHolderUids,
    ).length;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF0B1B3D) : AppColors.lightNavy,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Shareholders & Equity',
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Print Overall Equity Report',
            icon: const Icon(Icons.picture_as_pdf_rounded,
                color: AppColors.darkPrimaryGold),
            onPressed: () async {
              try {
                await ShareholderReportService.printOverallCompanyReport(
                  config: equityConfig,
                  holders: holders,
                  profitLogs: profitLogs,
                );
              } catch (e) {
                if (context.mounted) {
                  AppSnackBar.showError(context, 'PDF generation failed: $e');
                }
              }
            },
          ),
          IconButton(
            tooltip: 'Equity Settings',
            icon: const Icon(Icons.tune_rounded, color: AppColors.darkPrimaryGold),
            onPressed: () => _showEquitySettingsDialog(context, equityConfig),
          ),
          IconButton(
            tooltip: 'Add Shareholder',
            icon: const Icon(Icons.person_add_alt_1_rounded,
                color: AppColors.darkPrimaryGold),
            onPressed: () => _showAddShareholderModal(context, equityConfig),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: AppColors.darkPrimaryGold,
          indicatorWeight: 3,
          labelColor: AppColors.darkPrimaryGold,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Overview'),
                  if (pendingSignupCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$pendingSignupCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Profits & Payouts'),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Requests'),
                  if (pendingReqCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$pendingReqCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Ledger'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.darkPrimaryGold,
        foregroundColor: const Color(0xFF0B1B3D),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text(
          'Add Shareholder',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        onPressed: () => _showAddShareholderModal(context, equityConfig),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? const RadialGradient(
                  center: Alignment(0.0, -0.4),
                  radius: 1.4,
                  colors: [
                    Color(0xFF0F2656),
                    Color(0xFF0B1B3D),
                    Color(0xFF071229),
                  ],
                )
              : null,
        ),
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildOverviewTab(isDark),
            _buildMonthlyProfitsTab(isDark),
            _buildRequestsTab(isDark),
            _buildLedgerTab(isDark),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 1: OVERVIEW, YEAR-END QUEUE & CAP TABLE ====================

  Widget _buildOverviewTab(bool isDark) {
    final config =
        ref.watch(equityConfigStreamProvider).value ?? const EquityConfig();
    final holdersAsync = ref.watch(shareholdersStreamProvider);
    final holders = holdersAsync.value ?? [];
    final pendingSignupsRaw =
        ref.watch(pendingShareholdersStreamProvider).value ?? const [];
    final activeHolderUids =
        holders.where((h) => h.isActive).map((h) => h.uid).toSet();
    final pendingSignups = filterAndSortPendingShareholders(
      candidates: pendingSignupsRaw,
      activeShareholderUids: activeHolderUids,
    );
    final unpaidHolders = holders
        .where((h) => h.unpaidDividendBalanceLkr > 0)
        .toList()
      ..sort((a, b) =>
          b.unpaidDividendBalanceLkr.compareTo(a.unpaidDividendBalanceLkr));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        // Live Pending Self-Registered Shareholder Approvals
        _buildPendingSignupsSection(isDark, pendingSignups, config),

        // 4 KPI Cards (Dynamic Equity)
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                isDark: isDark,
                icon: Icons.pie_chart_rounded,
                title: 'Allocated Shares',
                value:
                    '${_intFmt.format(config.allocatedInvestorShares)} / ${_intFmt.format(config.investorPoolLimit)}',
                subtitle: '${_intFmt.format(config.availableInvestorShares)} left in pool',
                accent: AppColors.darkPrimaryGold,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKpiCard(
                isDark: isDark,
                icon: Icons.account_balance_rounded,
                title: 'Company Valuation',
                value: 'LKR ${_lkrCompactFmt.format(config.companyValuationLkr)}',
                subtitle: 'LKR ${config.sharePriceLkr.toStringAsFixed(0)} / share',
                accent: const Color(0xFF22C55E),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                isDark: isDark,
                icon: Icons.groups_rounded,
                title: 'Active Shareholders',
                value:
                    '${config.activeShareholderCount} / ${config.maxShareholders}',
                subtitle: 'Pvt Ltd legal cap',
                accent: const Color(0xFF38BDF8),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKpiCard(
                isDark: isDark,
                icon: Icons.verified_user_rounded,
                title: 'Pool Split (Founder/Inv)',
                value:
                    '${config.founderPercent.toStringAsFixed(1)}% / ${config.investorPoolPercent.toStringAsFixed(1)}%',
                subtitle: 'Min payout: LKR ${_lkrCompactFmt.format(config.minDividendPayoutLkr)}',
                accent: AppColors.darkHarvestGold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Investor Pool Utilization Card + Quick Actions
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCardSurface : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.donut_large_rounded,
                      color: AppColors.darkPrimaryGold, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${config.investorPoolPercent.toStringAsFixed(1)}% Investor Pool Utilization',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isDark ? Colors.white : AppColors.lightNavy,
                      ),
                    ),
                  ),
                  Text(
                    '${config.investorPoolUtilizationPercent.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: AppColors.darkPrimaryGold,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (config.investorPoolLimit > 0
                          ? config.allocatedInvestorShares /
                              config.investorPoolLimit
                          : 0.0)
                      .clamp(0.0, 1.0),
                  minHeight: 10,
                  backgroundColor: isDark
                      ? const Color(0xFF0B1B3D)
                      : const Color(0xFFE2E8F0),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.darkPrimaryGold),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkPrimaryGold,
                        side: const BorderSide(color: AppColors.darkPrimaryGold),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () =>
                          _showEquitySettingsDialog(context, config),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const Text(
                        'Edit Equity Settings',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: const Color(0xFF0B1B3D),
                        side: const BorderSide(color: AppColors.darkPrimaryGold),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async {
                        final profitLogs =
                            ref.read(monthlyProfitLogsStreamProvider).value ?? [];
                        await ShareholderReportService.printOverallCompanyReport(
                          config: config,
                          holders: holders,
                          profitLogs: profitLogs,
                        );
                      },
                      icon: const Icon(Icons.print_rounded,
                          size: 16, color: AppColors.darkPrimaryGold),
                      label: const Text(
                        'Print Overall PDF',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Year-End Payouts Queue Section
        if (unpaidHolders.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_rounded,
                  color: AppColors.darkPrimaryGold, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Year-End Payouts Queue (>= LKR ${_lkrCompactFmt.format(config.minDividendPayoutLkr)})',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.lightNavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...unpaidHolders.map((h) => _buildYearEndQueueTile(isDark, h, config)),
        ],

        const SizedBox(height: 20),

        // Cap Table Header
        Row(
          children: [
            Expanded(
              child: Text(
                'Shareholder Cap Table (Tap for Profit Ledger)',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.lightNavy,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _showAddShareholderModal(context, config),
              icon: const Icon(Icons.add_circle_outline_rounded,
                  size: 18, color: AppColors.darkPrimaryGold),
              label: const Text(
                'New Investor',
                style: TextStyle(
                  color: AppColors.darkPrimaryGold,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        holdersAsync.when(
          data: (list) {
            if (list.isEmpty) {
              return _buildEmptyState(
                isDark: isDark,
                icon: Icons.groups_outlined,
                title: 'No Shareholders Registered Yet',
                subtitle:
                    'Tap "+ Add Shareholder" to register an investor and allocate shares.',
              );
            }
            return Column(
              children: list
                  .map((h) => _buildShareholderCard(isDark, h, config))
                  .toList(),
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(color: AppColors.darkPrimaryGold),
            ),
          ),
          error: (e, _) => Text('Error loading shareholders: $e',
              style: const TextStyle(color: Colors.redAccent)),
        ),
      ],
    );
  }

  Widget _buildYearEndQueueTile(
    bool isDark,
    ShareholderProfile holder,
    EquityConfig config,
  ) {
    final eligible = holder.isEligibleForYearEndPayout(config.minDividendPayoutLkr);
    final accent = eligible ? const Color(0xFF22C55E) : const Color(0xFFF59E0B);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  holder.name,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: isDark ? Colors.white : AppColors.lightNavy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  eligible
                      ? 'Unpaid: LKR ${_lkrFmt.format(holder.unpaidDividendBalanceLkr)} • Eligible'
                      : 'Unpaid: LKR ${_lkrFmt.format(holder.unpaidDividendBalanceLkr)} • Rolls Over (< 5,000)',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  eligible ? const Color(0xFF22C55E) : const Color(0xFF1E293B),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () =>
                _showMarkShareholderPaidDialog(context, holder, config),
            child: Text(
              eligible ? 'Mark Paid' : 'View / Override',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCard({
    required bool isDark,
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppColors.lightNavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              color: accent,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShareholderCard(
    bool isDark,
    ShareholderProfile holder,
    EquityConfig config,
  ) {
    final pct = holder.ownershipPercentage(config.totalShares);
    final isActive = holder.isActive;
    final eligible = holder.isEligibleForYearEndPayout(config.minDividendPayoutLkr);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _showShareholderDetailSheet(context, holder, config),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCardSurface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor:
                      AppColors.darkPrimaryGold.withValues(alpha: 0.18),
                  child: Text(
                    holder.name.isNotEmpty ? holder.name[0].toUpperCase() : 'S',
                    style: const TextStyle(
                      color: AppColors.darkPrimaryGold,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        holder.name,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isDark ? Colors.white : AppColors.lightNavy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Cert: ${holder.certificateNo.isNotEmpty ? holder.certificateNo : "Pending"}  •  ${holder.email}',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isActive
                            ? const Color(0xFF22C55E)
                            : const Color(0xFF94A3B8))
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isActive
                          ? const Color(0xFF22C55E)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                  child: Text(
                    isActive ? 'ACTIVE' : 'EXITED',
                    style: TextStyle(
                      color: isActive
                          ? const Color(0xFF22C55E)
                          : const Color(0xFF94A3B8),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete Shareholder',
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444), size: 20),
                  onPressed: () => _showDeleteShareholderDialog(context, holder),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0B1B3D) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Shares (${pct.toStringAsFixed(2)}%)',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark
                                ? Colors.white54
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                        Text(
                          '${_intFmt.format(holder.sharesOwned)} sh • LKR ${_lkrCompactFmt.format(holder.totalInvestedLkr)}',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkPrimaryGold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Unpaid Dividends',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark
                                ? Colors.white54
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                        Text(
                          'LKR ${_lkrFmt.format(holder.unpaidDividendBalanceLkr)}',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: eligible
                                ? const Color(0xFF22C55E)
                                : (isDark ? Colors.white : AppColors.lightNavy),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.darkPrimaryGold,
                      side: const BorderSide(color: AppColors.darkPrimaryGold),
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _showIssueOrBuybackDialog(
                      context,
                      holder: holder,
                      config: config,
                      isIssue: true,
                    ),
                    icon: const Icon(Icons.add_chart_rounded, size: 15),
                    label: const Text(
                      'Issue',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFF59E0B),
                      side: const BorderSide(color: Color(0xFFF59E0B)),
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: holder.sharesOwned > 0
                        ? () => _showIssueOrBuybackDialog(
                              context,
                              holder: holder,
                              config: config,
                              isIssue: false,
                            )
                        : null,
                    icon: const Icon(Icons.assignment_return_outlined, size: 15),
                    label: const Text(
                      'Buy-Back',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          isDark ? Colors.white70 : AppColors.lightNavy,
                      side: BorderSide(
                        color: isDark
                            ? Colors.white24
                            : AppColors.lightCardBorder,
                      ),
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _showEditBankCertDialog(context, holder),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text(
                      'Bank/Cert',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 2: QUARTERLY PROFIT & DIVIDEND CONFIRMATION ====================

  Widget _buildMonthlyProfitsTab(bool isDark) {
    final config =
        ref.watch(equityConfigStreamProvider).value ?? const EquityConfig();
    final holders = ref.watch(shareholdersStreamProvider).value ?? [];
    final activeHolders =
        holders.where((h) => h.isActive && h.sharesOwned > 0).toList();
    final logsAsync = ref.watch(monthlyProfitLogsStreamProvider);
    final logs = logsAsync.value ?? [];

    final lockingRecord = EquityService.findLockingRecordForQuarter(
      logs: logs,
      year: _selectedYear,
      quarter: _selectedQuarter,
    );
    final alreadyLocked = lockingRecord != null;

    final systemProfit = _systemRevenue - _systemExpenses;
    final editedProfit =
        double.tryParse(_confirmedProfitCtrl.text.trim()) ?? systemProfit;
    final hasPositiveProfit = editedProfit > 0;

    double totalPreviewInvestorPayout = 0.0;
    if (hasPositiveProfit) {
      for (final h in activeHolders) {
        totalPreviewInvestorPayout +=
            EquityService.calculateProportionalMonthlyDividend(
          confirmedMonthlyProfit: editedProfit,
          investorPoolPercent: config.investorPoolPercent,
          sharesOwned: h.sharesOwned,
          investorPoolLimit: config.investorPoolLimit,
        );
      }
    }

    final quarters = [1, 2, 3, 4];
    final currentYear = DateTime.now().year;
    final yearsSet = <int>{
      currentYear - 2,
      currentYear - 1,
      currentYear,
      currentYear + 1,
      _selectedYear,
    };
    final years = yearsSet.toList()..sort();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        // Quarterly Profit Confirmation Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF16264C), Color(0xFF0F2656)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: AppColors.darkPrimaryGold.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_graph_rounded,
                      color: AppColors.darkPrimaryGold, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Quarterly Dividend Payout',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.darkPrimaryGold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.darkPrimaryGold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Text(
                      '3-MO CYCLE',
                      style: TextStyle(
                        color: AppColors.darkPrimaryGold,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Quarter & Year Pickers
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int>(
                      initialValue: _selectedQuarter,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF16264C),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: 'Quarter',
                        labelStyle: const TextStyle(color: Colors.white60),
                        filled: true,
                        fillColor: const Color(0xFF0B1B3D),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      items: quarters
                          .map((q) => DropdownMenuItem(
                                value: q,
                                child: Text(
                                  'Q$q (${quarterRangeLabel(q)})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedQuarter = val);
                          _loadSelectedQuarterLedger();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      initialValue: years.contains(_selectedYear)
                          ? _selectedYear
                          : currentYear,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF16264C),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: 'Year',
                        labelStyle: const TextStyle(color: Colors.white60),
                        filled: true,
                        fillColor: const Color(0xFF0B1B3D),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      items: years
                          .map((y) => DropdownMenuItem(
                                value: y,
                                child: Text('$y'),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedYear = val);
                          _loadSelectedQuarterLedger();
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_isLoadingQuarterLedger)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(
                    color: AppColors.darkPrimaryGold,
                    backgroundColor: Color(0xFF0B1B3D),
                  ),
                ),

              // 3-Month Breakdown & Combined Quarterly Totals
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1B3D),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Included Monthly Breakdown ($_selectedQuarterKey)',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(
                        color: AppColors.darkPrimaryGold,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_monthBreakdowns.isEmpty)
                      const Text(
                        'Calculating monthly breakdown...',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      )
                    else
                      ..._monthBreakdowns.map((m) {
                        final mProfit = m.netProfit;
                        final profitColor = mProfit >= 0
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFEF4444);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${m.monthLabel} (In ${_lkrCompactFmt.format(m.revenue)} / Out ${_lkrCompactFmt.format(m.expenses)})',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${mProfit >= 0 ? '' : '-'}LKR ${_lkrCompactFmt.format(mProfit.abs())}',
                                style: TextStyle(
                                  color: profitColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    const Divider(color: Colors.white12, height: 14),
                    _summaryLine('Combined Revenue ($_selectedQuarterKey)',
                        'LKR ${_lkrFmt.format(_systemRevenue)}'),
                    const SizedBox(height: 4),
                    _summaryLine('Combined Expenses ($_selectedQuarterKey)',
                        'LKR ${_lkrFmt.format(_systemExpenses)}'),
                    const Divider(color: Colors.white12, height: 14),
                    _summaryLine(
                      'Combined Quarterly Net Profit',
                      'LKR ${_lkrFmt.format(systemProfit)}',
                      gold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (alreadyLocked) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF22C55E)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.verified_rounded,
                          color: Color(0xFF22C55E), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          lockingRecord.monthKey == _selectedQuarterKey
                              ? '$_selectedPeriodLabel ($_selectedQuarterKey) is PAID & LOCKED. Distributed LKR ${_lkrFmt.format(lockingRecord.totalAllocatedInvestorPayout)} to shareholders.'
                              : '$_selectedQuarterKey is LOCKED because ${lockingRecord.periodLabel} (${lockingRecord.monthKey}) was already confirmed & distributed.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      disabledBackgroundColor:
                          Colors.white.withValues(alpha: 0.08),
                      disabledForegroundColor: Colors.white54,
                    ),
                    onPressed: null,
                    icon: const Icon(Icons.lock_rounded, size: 18),
                    label: Text(
                      'Locked — $_selectedQuarterKey Already Paid',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ] else ...[
                _modalTextField(
                  _confirmedProfitCtrl,
                  'Final Confirmed Quarterly Profit (LKR)',
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                _modalTextField(
                  _adjustmentReasonCtrl,
                  'Optional Adjustment Note (reserves, offline costs)',
                ),
                const SizedBox(height: 12),

                if (!hasPositiveProfit)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: Color(0xFFFCA5A5), size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Zero or negative profit quarter — dividend distribution is blocked until net profit exceeds LKR 0.',
                            style: TextStyle(
                              color: Color(0xFFFCA5A5),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Live Proportional Payout Preview Table
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1B3D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.darkPrimaryGold.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Live Quarterly Payout Preview (${config.investorPoolPercent.toStringAsFixed(1)}% Pool)',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(
                                color: AppColors.darkPrimaryGold,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Formula: Quarterly Profit × ${config.investorPoolPercent.toStringAsFixed(1)}% × (Shares / ${_intFmt.format(config.investorPoolLimit)})',
                        style: const TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                      const Divider(color: Colors.white12, height: 14),
                      if (activeHolders.isEmpty)
                        const Text(
                          'No active shareholders with shares > 0.',
                          style: TextStyle(color: Colors.white54, fontSize: 12),
                        )
                      else
                        ...activeHolders.map((h) {
                          final div = hasPositiveProfit
                              ? EquityService.calculateProportionalMonthlyDividend(
                                  confirmedMonthlyProfit: editedProfit,
                                  investorPoolPercent:
                                      config.investorPoolPercent,
                                  sharesOwned: h.sharesOwned,
                                  investorPoolLimit: config.investorPoolLimit,
                                )
                              : 0.0;
                          final pct = h.ownershipPercentage(config.totalShares);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${h.name} (${_intFmt.format(h.sharesOwned)} sh • ${pct.toStringAsFixed(2)}%)',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 12),
                                  ),
                                ),
                                Text(
                                  'LKR ${_lkrFmt.format(div)}',
                                  style: const TextStyle(
                                    color: AppColors.darkPrimaryGold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      const Divider(color: Colors.white12, height: 14),
                      _summaryLine(
                        'Total Distributed to Investors',
                        'LKR ${_lkrFmt.format(totalPreviewInvestorPayout)}',
                        gold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkPrimaryGold,
                      foregroundColor: const Color(0xFF0B1B3D),
                    ),
                    onPressed: (_isConfirmingProfit || !hasPositiveProfit)
                        ? null
                        : () => _confirmAndDistributeQuarter(
                              context,
                              systemProfit: systemProfit,
                              confirmedProfit: editedProfit,
                              totalInvestorPayout: totalPreviewInvestorPayout,
                            ),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      _isConfirmingProfit
                          ? 'Confirming...'
                          : 'Confirm & Distribute $_selectedQuarterKey Profit',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),

        Text(
          'Quarterly & Historical Profit Logs',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.lightNavy,
          ),
        ),
        const SizedBox(height: 10),
        logsAsync.when(
          data: (list) {
            if (list.isEmpty) {
              return _buildEmptyState(
                isDark: isDark,
                icon: Icons.calendar_month_outlined,
                title: 'No Confirmed Dividend Periods Yet',
                subtitle:
                    'Select a quarter above to review the 3-month profit totals and confirm investor distributions.',
              );
            }
            return Column(
              children: list.map((log) => _buildMonthlyLogCard(isDark, log)).toList(),
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(color: AppColors.darkPrimaryGold),
            ),
          ),
          error: (e, _) => Text('Error: $e',
              style: const TextStyle(color: Colors.redAccent)),
        ),
      ],
    );
  }

  Widget _buildMonthlyLogCard(bool isDark, MonthlyProfitLog log) {
    final isQuarterly =
        log.periodType == 'quarterly' || log.monthKey.contains('-Q');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  log.periodLabel,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.lightNavy,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: (isQuarterly
                          ? AppColors.darkPrimaryGold
                          : Colors.blueAccent)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isQuarterly ? 'QUARTERLY' : 'MONTHLY',
                  style: TextStyle(
                    color: isQuarterly
                        ? AppColors.darkPrimaryGold
                        : Colors.lightBlueAccent,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF22C55E)),
                ),
                child: const Text(
                  'PAID / LOCKED',
                  style: TextStyle(
                    color: Color(0xFF22C55E),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _miniMetric(
                  isDark,
                  'System Profit',
                  'LKR ${_lkrCompactFmt.format(log.systemCalculatedProfit)}',
                ),
              ),
              Expanded(
                child: _miniMetric(
                  isDark,
                  'Confirmed Profit',
                  'LKR ${_lkrCompactFmt.format(log.confirmedProfit)}',
                  highlight: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Investor Pool Distributed (${log.investorPoolPercentSnapshot.toStringAsFixed(1)}%): LKR ${_lkrFmt.format(log.totalAllocatedInvestorPayout)}',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (log.coveredMonths.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Covered Months: ${log.coveredMonths.join(', ')}',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ],
          if (log.adjustmentReason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Note: ${log.adjustmentReason}',
              style: const TextStyle(
                  color: AppColors.darkPrimaryGold,
                  fontSize: 11,
                  fontStyle: FontStyle.italic),
            ),
          ],
          if (log.confirmedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              'Confirmed: ${_dateTimeFmt.format(log.confirmedAt!)}',
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.white38 : Colors.black45,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmAndDistributeQuarter(
    BuildContext context, {
    required double systemProfit,
    required double confirmedProfit,
    required double totalInvestorPayout,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16264C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Confirm Quarterly Dividend Payout?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Period: $_selectedPeriodLabel ($_selectedQuarterKey)\n'
          'Covered Months: ${coveredMonthsForQuarter(_selectedYear, _selectedQuarter).join(', ')}\n'
          'System Profit: LKR ${_lkrFmt.format(systemProfit)}\n'
          'Final Confirmed Profit: LKR ${_lkrFmt.format(confirmedProfit)}\n'
          'Total Investor Payout Credited: LKR ${_lkrFmt.format(totalInvestorPayout)}\n\n'
          'This locks $_selectedQuarterKey and its 3 months to prevent duplicate payouts, and credits every active shareholder\'s unpaid dividend balance.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.darkPrimaryGold,
              foregroundColor: const Color(0xFF0B1B3D),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm & Distribute',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isConfirmingProfit = true);
    try {
      await ref.read(equityServiceProvider).confirmQuarterlyProfitAndDistribute(
            year: _selectedYear,
            quarter: _selectedQuarter,
            systemRevenue: _systemRevenue,
            systemExpenses: _systemExpenses,
            confirmedProfit: confirmedProfit,
            adjustmentReason: _adjustmentReasonCtrl.text,
          );
      _adjustmentReasonCtrl.clear();
      if (context.mounted) {
        AppSnackBar.showSuccess(
          context,
          '$_selectedPeriodLabel confirmed and quarterly dividends credited!',
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          e.toString().replaceAll('Exception:', '').trim(),
        );
      }
    } finally {
      if (mounted) setState(() => _isConfirmingProfit = false);
    }
  }

  Widget _miniMetric(bool isDark, String label, String value,
      {bool highlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: TextStyle(
            fontSize: 10,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: highlight
                ? AppColors.darkPrimaryGold
                : (isDark ? Colors.white : AppColors.lightNavy),
          ),
        ),
      ],
    );
  }

  // ==================== TAB 3: REQUESTS ====================

  Widget _buildRequestsTab(bool isDark) {
    final requestsAsync = ref.watch(shareRequestsStreamProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(
          'Shareholder Buy-More & Exit Requests',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.lightNavy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Approving executes an atomic share allocation or buy-back transaction immediately.',
          style: TextStyle(
            fontSize: 12,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 14),
        requestsAsync.when(
          data: (requests) {
            if (requests.isEmpty) {
              return _buildEmptyState(
                isDark: isDark,
                icon: Icons.mark_email_read_outlined,
                title: 'No Share Requests',
                subtitle:
                    'Submitted buy-more or buy-back requests from investors will appear here.',
              );
            }
            return Column(
              children: requests.map((r) => _buildRequestCard(isDark, r)).toList(),
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(color: AppColors.darkPrimaryGold),
            ),
          ),
          error: (e, _) =>
              Text('Error: $e', style: const TextStyle(color: Colors.redAccent)),
        ),
      ],
    );
  }

  Widget _buildRequestCard(bool isDark, ShareRequest req) {
    Color statusColor;
    switch (req.status) {
      case 'approved':
        statusColor = const Color(0xFF22C55E);
        break;
      case 'rejected':
        statusColor = const Color(0xFFEF4444);
        break;
      default:
        statusColor = AppColors.darkPrimaryGold;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: req.isPending
              ? AppColors.darkPrimaryGold.withValues(alpha: 0.55)
              : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  req.shareholderName,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isDark ? Colors.white : AppColors.lightNavy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  req.status.toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                req.isBuyMore ? Icons.trending_up_rounded : Icons.logout_rounded,
                size: 16,
                color: req.isBuyMore
                    ? const Color(0xFF22C55E)
                    : const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${req.isBuyMore ? "Buy Additional Shares" : "Buy-Back / Exit"}: ${_intFmt.format(req.requestedShares)} shares (Est. LKR ${_lkrCompactFmt.format(req.estimatedValueLkr)})',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: isDark ? Colors.white : AppColors.lightNavy,
                  ),
                ),
              ),
            ],
          ),
          if (req.note.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: "${req.note}"',
              style: TextStyle(
                fontSize: 12,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
          if (req.adminResponseNote.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Admin Decision Note: ${req.adminResponseNote}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.darkPrimaryGold,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            req.createdAt != null ? _dateTimeFmt.format(req.createdAt!) : 'Recently',
            style: TextStyle(
              fontSize: 10,
              color: isDark ? Colors.white38 : Colors.black45,
            ),
          ),
          if (req.isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      side: const BorderSide(color: Color(0xFFEF4444)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () =>
                        _showResolveRequestDialog(context, req, approve: false),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () =>
                        _showResolveRequestDialog(context, req, approve: true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ==================== TAB 4: AUDIT LEDGER ====================

  Widget _buildLedgerTab(bool isDark) {
    final txAsync = ref.watch(shareTransactionsStreamProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'Issue', 'Buy-Back', 'Deleted'].map((chip) {
                final selected = _ledgerFilter == chip;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(chip),
                    selected: selected,
                    selectedColor: AppColors.darkPrimaryGold,
                    backgroundColor:
                        isDark ? AppColors.darkCardSurface : Colors.white,
                    labelStyle: TextStyle(
                      color: selected
                          ? const Color(0xFF0B1B3D)
                          : (isDark ? Colors.white70 : AppColors.lightNavy),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _ledgerFilter = chip),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Expanded(
          child: txAsync.when(
            data: (txs) {
              final filtered = txs.where((t) {
                if (_ledgerFilter == 'Issue') return t.type == 'issue';
                if (_ledgerFilter == 'Buy-Back') return t.type == 'buyback';
                if (_ledgerFilter == 'Deleted') {
                  return t.type == 'shareholder_deleted';
                }
                return true;
              }).toList();

              if (filtered.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildEmptyState(
                      isDark: isDark,
                      icon: Icons.receipt_long_outlined,
                      title: 'No Share Transactions Yet',
                      subtitle:
                          'All immutable share issues, buy-backs, and deletions appear here.',
                    ),
                  ],
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: filtered.length,
                itemBuilder: (ctx, idx) {
                  final tx = filtered[idx];
                  final isIssue = tx.type == 'issue';
                  final isDeleted = tx.type == 'shareholder_deleted';
                  final badgeColor = isIssue
                      ? const Color(0xFF22C55E)
                      : (isDeleted
                          ? const Color(0xFFEF4444)
                          : const Color(0xFFF59E0B));
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCardSurface : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkCardBorder
                            : AppColors.lightCardBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: badgeColor),
                              ),
                              child: Text(
                                tx.type.toUpperCase(),
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                tx.shareholderName,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color:
                                      isDark ? Colors.white : AppColors.lightNavy,
                                ),
                              ),
                            ),
                            Text(
                              '${isIssue ? "+" : "-"}${_intFmt.format(tx.shares)} sh',
                              style: TextStyle(
                                color: badgeColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Cert: ${tx.certificateRef.isNotEmpty ? tx.certificateRef : "-"}  •  @ LKR ${tx.pricePerShare.toStringAsFixed(0)}',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary,
                                ),
                              ),
                            ),
                            Text(
                              'LKR ${_lkrCompactFmt.format(tx.totalValueLkr)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color:
                                    isDark ? Colors.white : AppColors.lightNavy,
                              ),
                            ),
                          ],
                        ),
                        if (tx.notes.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            tx.notes,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          tx.timestamp != null
                              ? _dateTimeFmt.format(tx.timestamp!)
                              : 'Recorded',
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark ? Colors.white38 : Colors.black45,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.darkPrimaryGold),
            ),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
        ),
      ],
    );
  }

  // ==================== SHAREHOLDER DETAIL SHEET (INDIVIDUAL LEDGER & PDF) ====================

  void _showShareholderDetailSheet(
    BuildContext context,
    ShareholderProfile initialHolder,
    EquityConfig config,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B1B3D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final holders = ref.watch(shareholdersStreamProvider).value ?? [];
            final holder = holders.firstWhere(
              (h) => h.uid == initialHolder.uid,
              orElse: () => initialHolder,
            );
            final liveConfig = ref.watch(equityConfigStreamProvider).value ?? config;
            final monthlyLogs = ref
                    .watch(shareholderMonthlyDividendsStreamProvider(holder.uid))
                    .value ??
                [];
            final settlements = ref
                    .watch(shareholderSettlementsStreamProvider(holder.uid))
                    .value ??
                [];

            final eligible =
                holder.isEligibleForYearEndPayout(liveConfig.minDividendPayoutLkr);
            final pct = holder.ownershipPercentage(liveConfig.totalShares);

            return Container(
              constraints:
                  BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.person_pin_rounded,
                          color: AppColors.darkPrimaryGold, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          holder.name,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Print Individual PDF',
                        icon: const Icon(Icons.print_rounded,
                            color: AppColors.darkPrimaryGold),
                        onPressed: () async {
                          await ShareholderReportService
                              .printIndividualShareholderReport(
                            holder: holder,
                            config: liveConfig,
                            monthlyLogs: monthlyLogs,
                            settlements: settlements,
                          );
                        },
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, color: Colors.white54),
                      ),
                    ],
                  ),
                  Text(
                    '${_intFmt.format(holder.sharesOwned)} shares (${pct.toStringAsFixed(2)}%)  •  Cert: ${holder.certificateNo}  •  NIC: ${holder.nic.isNotEmpty ? holder.nic : "-"}',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 12),

                  // KPI Summary Row
                  Row(
                    children: [
                      Expanded(
                        child: _detailKpi(
                          'Total Earned',
                          'LKR ${_lkrCompactFmt.format(holder.totalDividendsEarnedLkr)}',
                          Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _detailKpi(
                          'Total Paid',
                          'LKR ${_lkrCompactFmt.format(holder.totalDividendsPaidLkr)}',
                          const Color(0xFF22C55E),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _detailKpi(
                          'Unpaid Balance',
                          'LKR ${_lkrCompactFmt.format(holder.unpaidDividendBalanceLkr)}',
                          AppColors.darkPrimaryGold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Eligibility Banner + Mark Paid / Print Report Buttons
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (eligible
                              ? const Color(0xFF22C55E)
                              : const Color(0xFFF59E0B))
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: eligible
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eligible
                              ? 'Eligible for Year-End Bank Payout (>= LKR ${_lkrCompactFmt.format(liveConfig.minDividendPayoutLkr)})'
                              : 'Below LKR ${_lkrCompactFmt.format(liveConfig.minDividendPayoutLkr)} Minimum — Rolls Over (Not Eligible Yet)',
                          style: TextStyle(
                            color: eligible
                                ? const Color(0xFF22C55E)
                                : const Color(0xFFF59E0B),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bank: ${holder.bankName.isNotEmpty ? "${holder.bankName} (${holder.bankBranch}) • ${holder.accountNumber}" : "Bank details not provided yet"}',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: eligible
                                      ? const Color(0xFF22C55E)
                                      : const Color(0xFF1E293B),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 8, horizontal: 8),
                                ),
                                onPressed: holder.unpaidDividendBalanceLkr > 0
                                    ? () => _showMarkShareholderPaidDialog(
                                        context, holder, liveConfig)
                                    : null,
                                icon: const Icon(Icons.payments_outlined, size: 16),
                                label: Text(
                                  eligible ? 'Mark as Paid' : 'Settle (Override)',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: const TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.darkPrimaryGold,
                                  side: const BorderSide(
                                      color: AppColors.darkPrimaryGold),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 8, horizontal: 8),
                                ),
                                onPressed: () async {
                                  await ShareholderReportService
                                      .printIndividualShareholderReport(
                                    holder: holder,
                                    config: liveConfig,
                                    monthlyLogs: monthlyLogs,
                                    settlements: settlements,
                                  );
                                },
                                icon: const Icon(Icons.picture_as_pdf_rounded,
                                    size: 16),
                                label: const Text(
                                  'Print Report',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Scrollable Logs & Bank Settlement History
                  Expanded(
                    child: ListView(
                      children: [
                        const Text(
                          'Monthly Income Logs',
                          style: TextStyle(
                            color: AppColors.darkPrimaryGold,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (monthlyLogs.isEmpty)
                          const Text(
                            'No monthly dividends credited yet.',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          )
                        else
                          ...monthlyLogs.map((l) => Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16264C),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l.periodLabel,
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                          Text(
                                            '${_intFmt.format(l.sharesSnapshot)} shares • Profit LKR ${_lkrCompactFmt.format(l.confirmedMonthlyProfitSnapshot)}',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                            style: const TextStyle(
                                                color: Colors.white60,
                                                fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'LKR ${_lkrFmt.format(l.dividendAmountLkr)}',
                                          style: const TextStyle(
                                            color: AppColors.darkPrimaryGold,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                        Text(
                                          l.payoutStatus.toUpperCase(),
                                          style: TextStyle(
                                            color: l.isPaid
                                                ? const Color(0xFF22C55E)
                                                : const Color(0xFFF59E0B),
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )),
                        const SizedBox(height: 14),
                        const Text(
                          'Bank Settlement History',
                          style: TextStyle(
                            color: AppColors.darkPrimaryGold,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (settlements.isEmpty)
                          const Text(
                            'No bank settlements paid out yet.',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          )
                        else
                          ...settlements.map((s) => Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16264C),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Ref: ${s.paymentReference}',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                          Text(
                                            '${s.paidAt != null ? _dateFmt.format(s.paidAt!) : "-"} • ${s.bankName} ${s.accountNumber}',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                            style: const TextStyle(
                                                color: Colors.white60,
                                                fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'LKR ${_lkrFmt.format(s.amountPaidLkr)}',
                                      style: const TextStyle(
                                        color: Color(0xFF22C55E),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _detailKpi(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF16264C),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: const TextStyle(color: Colors.white60, fontSize: 10),
          ),
          const SizedBox(height: 4),
          Text(
            val,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== DIALOGS & MODALS ====================

  void _showEquitySettingsDialog(BuildContext context, EquityConfig config) {
    final valuationCtrl = TextEditingController(
        text: config.companyValuationLkr.toStringAsFixed(0));
    final poolPctCtrl = TextEditingController(
        text: config.investorPoolPercent.toStringAsFixed(1));
    final sharePriceCtrl =
        TextEditingController(text: config.sharePriceLkr.toStringAsFixed(0));
    final minPayoutCtrl = TextEditingController(
        text: config.minDividendPayoutLkr.toStringAsFixed(0));
    final notesCtrl = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            final val = double.tryParse(valuationCtrl.text.trim()) ?? 0.0;
            final pct = double.tryParse(poolPctCtrl.text.trim()) ?? 0.0;
            final price = double.tryParse(sharePriceCtrl.text.trim()) ?? 100.0;
            final totalSh = price > 0 ? (val / price).round() : 0;
            final poolLimit = (totalSh * (pct / 100.0)).round();
            final belowAllocated = poolLimit < config.allocatedInvestorShares;

            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.tune_rounded, color: AppColors.darkPrimaryGold),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Dynamic Equity Settings',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: math.min(MediaQuery.of(ctx).size.width - 40, 420),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    _modalTextField(
                      valuationCtrl,
                      'Company Valuation (LKR)',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDlgState(() {}),
                    ),
                    const SizedBox(height: 8),
                    _modalTextField(
                      poolPctCtrl,
                      'Dedicated Shareholder Percentage (%)',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setDlgState(() {}),
                    ),
                    const SizedBox(height: 8),
                    _modalTextField(
                      sharePriceCtrl,
                      'Share Price (LKR)',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDlgState(() {}),
                    ),
                    const SizedBox(height: 8),
                    _modalTextField(
                      minPayoutCtrl,
                      'Min Year-End Payout (LKR)',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 8),
                    _modalTextField(notesCtrl, 'Audit Reason / Board Minute Note'),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1B3D),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: belowAllocated
                              ? const Color(0xFFEF4444)
                              : AppColors.darkPrimaryGold.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Resulting Total Shares: ${_intFmt.format(totalSh)}',
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                          Text(
                            'Resulting Investor Pool Limit: ${_intFmt.format(poolLimit)} sh',
                            style: TextStyle(
                              color: belowAllocated
                                  ? const Color(0xFFEF4444)
                                  : AppColors.darkPrimaryGold,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          if (belowAllocated)
                            Text(
                              'Error: Pool limit cannot be below ${_intFmt.format(config.allocatedInvestorShares)} allocated shares!',
                              style: const TextStyle(
                                  color: Color(0xFFFCA5A5), fontSize: 11),
                            ),
                        ],
                      ),
                    ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkPrimaryGold,
                    foregroundColor: const Color(0xFF0B1B3D),
                  ),
                  onPressed: (isSaving || belowAllocated)
                      ? null
                      : () async {
                          setDlgState(() => isSaving = true);
                          try {
                            await ref.read(equityServiceProvider).updateEquityConfig(
                                  companyValuationLkr: val,
                                  investorPoolPercent: pct,
                                  sharePriceLkr: price,
                                  minDividendPayoutLkr:
                                      double.tryParse(minPayoutCtrl.text.trim()) ??
                                          5000.0,
                                  notes: notesCtrl.text,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showSuccess(
                                context,
                                'Equity settings updated & logged to audit history.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackBar.showError(
                                context,
                                e.toString().replaceAll('Exception:', '').trim(),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setDlgState(() => isSaving = false);
                          }
                        },
                  child: const Text('Save Settings',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showMarkShareholderPaidDialog(
    BuildContext context,
    ShareholderProfile holder,
    EquityConfig config,
  ) {
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    DateTime paidDate = DateTime.now();
    bool allowOverride = false;
    bool isSaving = false;
    final belowMinimum =
        holder.unpaidDividendBalanceLkr < config.minDividendPayoutLkr;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text(
                'Settle Unpaid Dividends',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1B3D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            holder.name,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Amount Due: LKR ${_lkrFmt.format(holder.unpaidDividendBalanceLkr)}',
                            style: const TextStyle(
                              color: AppColors.darkPrimaryGold,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Bank: ${holder.bankName.isNotEmpty ? holder.bankName : "Not Set"} (${holder.bankBranch})\n'
                            'Acc Name: ${holder.accountHolderName.isNotEmpty ? holder.accountHolderName : "-"}\n'
                            'Acc No: ${holder.accountNumber.isNotEmpty ? holder.accountNumber : "-"}',
                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (belowMinimum) ...[
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: allowOverride,
                        activeColor: AppColors.darkPrimaryGold,
                        title: Text(
                          'Override LKR ${_lkrCompactFmt.format(config.minDividendPayoutLkr)} minimum (e.g., exiting shareholder)',
                          style: const TextStyle(
                              color: Color(0xFFFDE68A), fontSize: 11),
                        ),
                        onChanged: (v) =>
                            setDlgState(() => allowOverride = v == true),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _modalTextField(
                      refCtrl,
                      'Bank Transfer Reference / Slip No. *',
                    ),
                    const SizedBox(height: 8),
                    _modalTextField(notesCtrl, 'Optional Settlement Notes'),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                      ),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: paidDate,
                          firstDate: DateTime(2023),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setDlgState(() => paidDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_today, size: 15),
                      label: Text('Payment Date: ${_dateFmt.format(paidDate)}'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving || (belowMinimum && !allowOverride)
                      ? null
                      : () async {
                          setDlgState(() => isSaving = true);
                          try {
                            await ref
                                .read(equityServiceProvider)
                                .markShareholderDividendsAsPaid(
                                  shareholderUid: holder.uid,
                                  paymentReference: refCtrl.text,
                                  paidDate: paidDate,
                                  notes: notesCtrl.text,
                                  allowBelowMinimumOverride: allowOverride,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showSuccess(
                                context,
                                'Recorded bank settlement for ${holder.name}.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackBar.showError(
                                context,
                                e.toString().replaceAll('Exception:', '').trim(),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setDlgState(() => isSaving = false);
                          }
                        },
                  child: const Text('Confirm Paid',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteShareholderDialog(
    BuildContext context,
    ShareholderProfile holder,
  ) {
    final reasonCtrl = TextEditingController();
    bool isDeleting = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Delete Shareholder?',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You are about to permanently remove ${holder.name}.\n\n'
                      '• Shares Owned: ${_intFmt.format(holder.sharesOwned)} shares (will return to the investor pool)\n'
                      '• Current Unpaid Dividend Balance: LKR ${_lkrFmt.format(holder.unpaidDividendBalanceLkr)}\n\n'
                      'This will revoke their Investor Portal access immediately and write an immutable audit entry.',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    _modalTextField(reasonCtrl, 'Optional Deletion Reason'),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDlgState(() => isDeleting = true);
                          try {
                            await ref.read(equityServiceProvider).deleteShareholder(
                                  uid: holder.uid,
                                  reason: reasonCtrl.text,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showInfo(
                                context,
                                'Shareholder ${holder.name} removed & shares returned to pool.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackBar.showError(
                                context,
                                e.toString().replaceAll('Exception:', '').trim(),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setDlgState(() => isDeleting = false);
                          }
                        },
                  child: Text(isDeleting ? 'Deleting...' : 'Delete Permanently'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddShareholderModal(BuildContext context, EquityConfig config) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final nicCtrl = TextEditingController();
    final sharesCtrl = TextEditingController(text: '500');
    final certCtrl = TextEditingController();
    final bankNameCtrl = TextEditingController();
    final branchCtrl = TextEditingController();
    final accNoCtrl = TextEditingController();
    final accHolderCtrl = TextEditingController();
    bool sendResetEmail = true;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B1B3D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final sharesVal = int.tryParse(sharesCtrl.text.trim()) ?? 0;
            final previewCost = sharesVal * config.sharePriceLkr;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.person_add_alt_1_rounded,
                              color: AppColors.darkPrimaryGold),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Register New Shareholder',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close, color: Colors.white54),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Available in Pool: ${_intFmt.format(config.availableInvestorShares)} shares  •  Cap: ${config.activeShareholderCount}/${config.maxShareholders}',
                        style: const TextStyle(
                            color: AppColors.darkPrimaryGold, fontSize: 12),
                      ),
                      const SizedBox(height: 14),
                      _modalTextField(nameCtrl, 'Full Name *',
                          validator: _reqValidator),
                      const SizedBox(height: 10),
                      _modalTextField(
                        emailCtrl,
                        'Email Address *',
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) {
                          if (v == null || !v.contains('@')) {
                            return 'Enter a valid email';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      _modalTextField(
                        passwordCtrl,
                        'Temporary Login Password (min 6 chars) *',
                        obscureText: true,
                        validator: (v) {
                          if (v == null || v.length < 6) {
                            return 'Minimum 6 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Send password setup/reset email automatically',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        activeThumbColor: AppColors.darkPrimaryGold,
                        value: sendResetEmail,
                        onChanged: (val) =>
                            setModalState(() => sendResetEmail = val),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: _modalTextField(phoneCtrl, 'Phone Number')),
                          const SizedBox(width: 10),
                          Expanded(child: _modalTextField(nicCtrl, 'NIC / Passport')),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _modalTextField(
                              sharesCtrl,
                              'Initial Shares *',
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setModalState(() {}),
                              validator: (v) {
                                final n = int.tryParse(v ?? '');
                                if (n == null || n < 0) return 'Invalid number';
                                if (n > config.availableInvestorShares) {
                                  return 'Max ${config.availableInvestorShares}';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _modalTextField(certCtrl, 'Share Certificate No.'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16264C),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppColors.darkPrimaryGold
                                  .withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'Initial Investment Value: LKR ${_lkrFmt.format(previewCost)} (${(config.totalShares > 0 ? (sharesVal / config.totalShares) * 100 : 0.0).toStringAsFixed(2)}% Equity)',
                          style: const TextStyle(
                            color: AppColors.darkPrimaryGold,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Dividend Bank Account Details (Optional)',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _modalTextField(bankNameCtrl, 'Bank Name')),
                          const SizedBox(width: 10),
                          Expanded(child: _modalTextField(branchCtrl, 'Branch')),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _modalTextField(accNoCtrl, 'Account Number')),
                          const SizedBox(width: 10),
                          Expanded(child: _modalTextField(accHolderCtrl, 'Account Holder')),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.darkPrimaryGold,
                            foregroundColor: const Color(0xFF0B1B3D),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setModalState(() => isSubmitting = true);
                                  try {
                                    await ref
                                        .read(equityServiceProvider)
                                        .registerShareholderWithAuth(
                                          name: nameCtrl.text,
                                          email: emailCtrl.text,
                                          tempPassword: passwordCtrl.text,
                                          phone: phoneCtrl.text,
                                          nic: nicCtrl.text,
                                          bankName: bankNameCtrl.text,
                                          bankBranch: branchCtrl.text,
                                          accountNumber: accNoCtrl.text,
                                          accountHolderName: accHolderCtrl.text,
                                          initialShares: int.tryParse(
                                                  sharesCtrl.text.trim()) ??
                                              0,
                                          certificateNo: certCtrl.text,
                                          sendPasswordResetEmail: sendResetEmail,
                                        );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (context.mounted) {
                                      AppSnackBar.showSuccess(
                                        context,
                                        'Shareholder ${nameCtrl.text.trim()} registered securely without logging Admin out.',
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      AppSnackBar.showError(
                                        context,
                                        e
                                            .toString()
                                            .replaceAll('Exception:', '')
                                            .trim(),
                                      );
                                    }
                                  } finally {
                                    if (ctx.mounted) {
                                      setModalState(() => isSubmitting = false);
                                    }
                                  }
                                },
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Color(0xFF0B1B3D),
                                  ),
                                )
                              : const Text(
                                  'Create Account & Issue Shares',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showIssueOrBuybackDialog(
    BuildContext context, {
    required ShareholderProfile holder,
    required EquityConfig config,
    required bool isIssue,
  }) {
    final sharesCtrl = TextEditingController();
    final certCtrl = TextEditingController(text: holder.certificateNo);
    final notesCtrl = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            final count = int.tryParse(sharesCtrl.text.trim()) ?? 0;
            final val = count * config.sharePriceLkr;

            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Icon(
                    isIssue
                        ? Icons.add_chart_rounded
                        : Icons.assignment_return_outlined,
                    color: isIssue
                        ? AppColors.darkPrimaryGold
                        : const Color(0xFFF59E0B),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isIssue ? 'Issue Shares' : 'Buy-Back Shares',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${holder.name} (Current: ${_intFmt.format(holder.sharesOwned)} shares)',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isIssue
                          ? 'Available in Pool: ${_intFmt.format(config.availableInvestorShares)} shares'
                          : 'Max Buy-Back: ${_intFmt.format(holder.sharesOwned)} shares',
                      style: const TextStyle(
                          color: AppColors.darkPrimaryGold, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    _modalTextField(
                      sharesCtrl,
                      'Number of Shares',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDlgState(() {}),
                    ),
                    const SizedBox(height: 10),
                    _modalTextField(certCtrl, 'Certificate Ref'),
                    const SizedBox(height: 10),
                    _modalTextField(notesCtrl, 'Audit Notes'),
                    const SizedBox(height: 10),
                    Text(
                      'Transaction Value: LKR ${_lkrFmt.format(val)}',
                      style: const TextStyle(
                        color: AppColors.darkPrimaryGold,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isIssue
                        ? AppColors.darkPrimaryGold
                        : const Color(0xFFF59E0B),
                    foregroundColor: const Color(0xFF0B1B3D),
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          final shares = int.tryParse(sharesCtrl.text.trim()) ?? 0;
                          if (shares <= 0) {
                            AppSnackBar.showError(
                                context, 'Enter a valid share count > 0');
                            return;
                          }
                          setDlgState(() => isSaving = true);
                          try {
                            final svc = ref.read(equityServiceProvider);
                            if (isIssue) {
                              await svc.issueAdditionalShares(
                                shareholderUid: holder.uid,
                                shares: shares,
                                certificateRef: certCtrl.text,
                                notes: notesCtrl.text,
                              );
                            } else {
                              await svc.buybackShares(
                                shareholderUid: holder.uid,
                                shares: shares,
                                certificateRef: certCtrl.text,
                                notes: notesCtrl.text,
                              );
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showSuccess(
                                context,
                                '${isIssue ? "Issued" : "Bought back"} $shares shares for ${holder.name}.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackBar.showError(
                                context,
                                e.toString().replaceAll('Exception:', '').trim(),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setDlgState(() => isSaving = false);
                          }
                        },
                  child: Text(isIssue ? 'Issue' : 'Confirm Buy-Back'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditBankCertDialog(BuildContext context, ShareholderProfile holder) {
    final nameCtrl = TextEditingController(text: holder.name);
    final phoneCtrl = TextEditingController(text: holder.phone);
    final nicCtrl = TextEditingController(text: holder.nic);
    final certCtrl = TextEditingController(text: holder.certificateNo);
    final bankCtrl = TextEditingController(text: holder.bankName);
    final branchCtrl = TextEditingController(text: holder.bankBranch);
    final accCtrl = TextEditingController(text: holder.accountNumber);
    final holderCtrl = TextEditingController(text: holder.accountHolderName);
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text(
                'Edit Shareholder & Bank Details',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _modalTextField(nameCtrl, 'Full Name'),
                    const SizedBox(height: 8),
                    _modalTextField(phoneCtrl, 'Phone'),
                    const SizedBox(height: 8),
                    _modalTextField(nicCtrl, 'NIC'),
                    const SizedBox(height: 8),
                    _modalTextField(certCtrl, 'Certificate No.'),
                    const SizedBox(height: 8),
                    _modalTextField(bankCtrl, 'Bank Name'),
                    const SizedBox(height: 8),
                    _modalTextField(branchCtrl, 'Bank Branch'),
                    const SizedBox(height: 8),
                    _modalTextField(accCtrl, 'Account Number'),
                    const SizedBox(height: 8),
                    _modalTextField(holderCtrl, 'Account Holder Name'),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkPrimaryGold,
                    foregroundColor: const Color(0xFF0B1B3D),
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          setDlgState(() => isSaving = true);
                          try {
                            await ref
                                .read(equityServiceProvider)
                                .updateShareholderDetails(
                                  uid: holder.uid,
                                  name: nameCtrl.text,
                                  phone: phoneCtrl.text,
                                  nic: nicCtrl.text,
                                  bankName: bankCtrl.text,
                                  bankBranch: branchCtrl.text,
                                  accountNumber: accCtrl.text,
                                  accountHolderName: holderCtrl.text,
                                  certificateNo: certCtrl.text,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showSuccess(
                                context,
                                'Updated details for ${nameCtrl.text.trim()}.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackBar.showError(
                                  context, 'Failed to update: $e');
                            }
                          } finally {
                            if (ctx.mounted) setDlgState(() => isSaving = false);
                          }
                        },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showResolveRequestDialog(
    BuildContext context,
    ShareRequest req, {
    required bool approve,
  }) {
    final noteCtrl = TextEditingController();
    final certCtrl = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text(
                approve ? 'Approve Share Request' : 'Reject Share Request',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${req.shareholderName} requests ${req.isBuyMore ? "to buy" : "buy-back of"} ${_intFmt.format(req.requestedShares)} shares (LKR ${_lkrCompactFmt.format(req.estimatedValueLkr)}).',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (approve) ...[
                    _modalTextField(certCtrl, 'Certificate Ref (optional)'),
                    const SizedBox(height: 8),
                  ],
                  _modalTextField(noteCtrl, 'Admin Decision Note'),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: approve
                        ? const Color(0xFF22C55E)
                        : const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          setDlgState(() => isSaving = true);
                          try {
                            await ref
                                .read(equityServiceProvider)
                                .resolveShareRequest(
                                  requestId: req.id,
                                  approve: approve,
                                  adminNote: noteCtrl.text,
                                  certificateRef: certCtrl.text,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showSuccess(
                                context,
                                approve
                                    ? 'Request approved & shares updated atomically.'
                                    : 'Request rejected.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackBar.showError(
                                context,
                                e.toString().replaceAll('Exception:', '').trim(),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setDlgState(() => isSaving = false);
                          }
                        },
                  child: Text(approve ? 'Approve & Execute' : 'Reject Request'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==================== UI HELPERS ====================

  Widget _summaryLine(String label, String val, {bool gold = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Text(
          val,
          style: TextStyle(
            color: gold ? AppColors.darkPrimaryGold : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState({
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
        ),
      ),
      child: Column(
        children: [
          Icon(icon,
              size: 42,
              color: AppColors.darkPrimaryGold.withValues(alpha: 0.75)),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: isDark ? Colors.white : AppColors.lightNavy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingSignupsSection(
    bool isDark,
    List<PendingShareholderSignup> pendingSignups,
    EquityConfig config,
  ) {
    if (pendingSignups.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 16,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'No pending shareholder approvals',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkPrimaryGold.withValues(alpha: 0.08)
            : AppColors.darkPrimaryGold.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.darkPrimaryGold.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.how_to_reg_rounded,
                color: AppColors.darkPrimaryGold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pending Shareholder Sign-Ups',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.lightNavy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF22C55E)),
                ),
                child: Text(
                  '${pendingSignups.length} Waiting',
                  style: const TextStyle(
                    color: Color(0xFF22C55E),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...pendingSignups.map(
            (applicant) =>
                _buildPendingSignupCard(isDark, applicant, config),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingSignupCard(
    bool isDark,
    PendingShareholderSignup applicant,
    EquityConfig config,
  ) {
    final displayName =
        applicant.name.isNotEmpty ? applicant.name : 'Unnamed Applicant';
    final registeredText = applicant.createdAt != null
        ? _dateTimeFmt.format(applicant.createdAt!)
        : 'Recently registered';

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCardSurface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor:
                    AppColors.darkPrimaryGold.withValues(alpha: 0.18),
                child: Text(
                  displayName[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.darkPrimaryGold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.lightNavy,
                      ),
                    ),
                    Text(
                      applicant.email.isNotEmpty
                          ? applicant.email
                          : 'No email provided',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.darkPrimaryGold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.darkPrimaryGold),
                ),
                child: const Text(
                  'PENDING',
                  style: TextStyle(
                    color: AppColors.darkPrimaryGold,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.phone_outlined,
                size: 14,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  applicant.phone.isNotEmpty
                      ? applicant.phone
                      : 'No phone number',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 14,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Registered: $registeredText',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEF4444),
                    side: const BorderSide(color: Color(0xFFEF4444)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () =>
                      _showRejectPendingShareholderDialog(context, applicant),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text(
                    'Reject',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _showApprovePendingShareholderDialog(
                    context,
                    applicant,
                    config,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text(
                    'Approve',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showApprovePendingShareholderDialog(
    BuildContext context,
    PendingShareholderSignup applicant,
    EquityConfig config,
  ) {
    final sharesCtrl = TextEditingController(text: '0');
    final displayName =
        applicant.name.isNotEmpty ? applicant.name : applicant.email;
    bool isSubmitting = false;
    String? inlineError;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final sharesVal = int.tryParse(sharesCtrl.text.trim()) ?? 0;
            final previewCost = sharesVal * config.sharePriceLkr;

            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.verified_user_rounded, color: Color(0xFF22C55E)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Approve Shareholder',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Email: ${applicant.email}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Text(
                      'Phone: ${applicant.phone.isNotEmpty ? applicant.phone : "Not provided"}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Pool Available: ${_intFmt.format(config.availableInvestorShares)} shares • Cap: ${config.activeShareholderCount}/${config.maxShareholders}',
                      style: const TextStyle(
                        color: AppColors.darkPrimaryGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: sharesCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      onChanged: (_) => setDialogState(() => inlineError = null),
                      decoration: InputDecoration(
                        labelText: 'Initial Shares to Assign (Optional)',
                        hintText: '0',
                        labelStyle: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (sharesVal > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Investment Value: LKR ${_lkrFmt.format(previewCost)}',
                        style: const TextStyle(
                          color: Color(0xFF22C55E),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    if (inlineError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        inlineError!,
                        style: const TextStyle(
                          color: Color(0xFFFCA5A5),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.white60),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final raw = sharesCtrl.text.trim();
                          final parsed = raw.isEmpty ? 0 : int.tryParse(raw);
                          if (parsed == null || parsed < 0) {
                            setDialogState(() {
                              inlineError =
                                  'Enter a valid non-negative whole share count.';
                            });
                            return;
                          }
                          if (parsed > config.availableInvestorShares) {
                            setDialogState(() {
                              inlineError =
                                  'Exceeds available investor pool (${_intFmt.format(config.availableInvestorShares)} shares left).';
                            });
                            return;
                          }

                          setDialogState(() {
                            isSubmitting = true;
                            inlineError = null;
                          });
                          try {
                            await ref
                                .read(equityServiceProvider)
                                .approvePendingShareholder(
                                  applicant: applicant,
                                  initialShares: parsed,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showSuccess(
                                context,
                                'Approved $displayName as a Shareholder',
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              setDialogState(() {
                                isSubmitting = false;
                                inlineError =
                                    e.toString().replaceFirst('Exception: ', '');
                              });
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'APPROVE',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showRejectPendingShareholderDialog(
    BuildContext context,
    PendingShareholderSignup applicant,
  ) {
    final displayName =
        applicant.name.isNotEmpty ? applicant.name : applicant.email;
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16264C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.person_off_rounded, color: Color(0xFFEF4444)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Reject Sign-Up?',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                'Reject shareholder registration for "$displayName" (${applicant.email})? No shareholder profile will be created.',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.white60),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);
                          try {
                            await ref
                                .read(equityServiceProvider)
                                .rejectPendingShareholder(applicant: applicant);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackBar.showInfo(
                                context,
                                'Rejected sign-up for $displayName',
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              setDialogState(() => isSubmitting = false);
                            }
                            if (context.mounted) {
                              AppSnackBar.showError(
                                context,
                                'Failed to reject: $e',
                              );
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'REJECT',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String? _reqValidator(String? val) {
    if (val == null || val.trim().isEmpty) return 'Required';
    return null;
  }

  Widget _modalTextField(
    TextEditingController controller,
    String label, {
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      onChanged: onChanged,
      validator: validator,
      style: const TextStyle(
          color: Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
        floatingLabelStyle: const TextStyle(
          color: AppColors.darkPrimaryGold,
          fontWeight: FontWeight.bold,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
