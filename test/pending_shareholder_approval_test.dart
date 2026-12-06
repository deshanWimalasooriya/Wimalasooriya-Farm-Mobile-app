import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/equity_models.dart';
import 'package:wimalasooriya_farm/models/farm_models.dart';
import 'package:wimalasooriya_farm/providers/farm_providers.dart';
import 'package:wimalasooriya_farm/screens/shareholders_screen.dart';
import 'package:wimalasooriya_farm/services/equity_service.dart';

class _FakeEquityService implements EquityService {
  PendingShareholderSignup? lastApproved;
  int? lastApprovedShares;
  PendingShareholderSignup? lastRejected;

  @override
  Future<void> ensureEquityConfigInitialized() async {}

  @override
  Future<void> syncShareholderSummary() async {}

  @override
  Future<QuarterlyLedgerCalculation> calculateQuarterlyLedger(
    int year,
    int quarter,
  ) async {
    return const QuarterlyLedgerCalculation(
      year: 2026,
      quarter: 4,
      months: [],
      totalRevenue: 0.0,
      totalExpenses: 0.0,
    );
  }

  @override
  Future<void> approvePendingShareholder({
    required PendingShareholderSignup applicant,
    int initialShares = 0,
    String certificateNo = '',
    String notes = 'Self-registered shareholder approved by admin',
  }) async {
    lastApproved = applicant;
    lastApprovedShares = initialShares;
  }

  @override
  Future<void> rejectPendingShareholder({
    required PendingShareholderSignup applicant,
  }) async {
    lastRejected = applicant;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PendingShareholderSignup model & filtering', () {
    test('fromMap parses fields safely with trimmed defaults', () {
      final p = PendingShareholderSignup.fromMap(
        {
          'name': '  Nimali Perera  ',
          'email': 'nimali@example.com',
          'phone': '0771234567',
          'status': 'PENDING',
          'createdAt': '2026-12-06T08:30:00Z',
        },
        'uid_123',
      );
      expect(p.uid, 'uid_123');
      expect(p.name, 'Nimali Perera');
      expect(p.email, 'nimali@example.com');
      expect(p.phone, '0771234567');
      expect(p.status, 'pending');
      expect(p.createdAt, isNotNull);
    });

    test('filterAndSortPendingShareholders excludes active/rejected and sorts newest first', () {
      final tOld = DateTime(2026, 12, 1, 9, 0);
      final tNew = DateTime(2026, 12, 6, 12, 0);

      final candidates = [
        PendingShareholderSignup(
          uid: 'u_old',
          name: 'Older Pending',
          email: 'old@example.com',
          status: 'pending',
          createdAt: tOld,
        ),
        PendingShareholderSignup(
          uid: 'u_active_doc',
          name: 'Already Shareholder',
          email: 'active@example.com',
          status: 'pending',
          createdAt: tNew,
        ),
        PendingShareholderSignup(
          uid: 'u_rejected',
          name: 'Rejected Investor',
          email: 'rej@example.com',
          status: 'rejected',
          createdAt: tNew,
        ),
        PendingShareholderSignup(
          uid: 'u_new',
          name: 'Newest Pending',
          email: 'new@example.com',
          status: '',
          createdAt: tNew,
        ),
      ];

      final result = filterAndSortPendingShareholders(
        candidates: candidates,
        activeShareholderUids: const {'u_active_doc'},
      );

      expect(result.map((e) => e.uid).toList(), ['u_new', 'u_old']);
    });
  });

  group('ShareholdersScreen Pending Approvals UI', () {
    Widget buildScreen({
      required _FakeEquityService service,
      required List<PendingShareholderSignup> pending,
    }) {
      final adminUser = AppUser(
        uid: 'admin_1',
        name: 'Farm Admin',
        email: 'admin@wimalasooriya.lk',
        role: 'admin',
      );
      const config = EquityConfig(
        investorPoolLimit: 10000,
        allocatedInvestorShares: 1000,
        activeShareholderCount: 2,
        maxShareholders: 49,
        sharePriceLkr: 100.0,
      );

      return ProviderScope(
        overrides: [
          equityServiceProvider.overrideWithValue(service),
          currentUserStreamProvider.overrideWith((_) => Stream.value(adminUser)),
          equityConfigStreamProvider.overrideWith((_) => Stream.value(config)),
          shareholdersStreamProvider.overrideWith((_) => Stream.value(const [])),
          monthlyProfitLogsStreamProvider.overrideWith((_) => Stream.value(const [])),
          shareRequestsStreamProvider.overrideWith((_) => Stream.value(const [])),
          pendingShareholdersStreamProvider.overrideWith((_) => Stream.value(pending)),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const ShareholdersScreen(),
        ),
      );
    }

    testWidgets('shows subtle empty status when zero pending approvals exist', (tester) async {
      tester.view.physicalSize = const Size(720, 1440);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeService = _FakeEquityService();
      await tester.pumpWidget(buildScreen(service: fakeService, pending: const []));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('No pending shareholder approvals'), findsOneWidget);
      expect(find.text('Pending Shareholder Sign-Ups'), findsNothing);
    });

    testWidgets('renders pending signup card and approves with optional shares cleanly on 360dp', (tester) async {
      tester.view.physicalSize = const Size(720, 1440);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeService = _FakeEquityService();
      final pending = [
        PendingShareholderSignup(
          uid: 'inv_001',
          name: 'Kasun Rajapaksha',
          email: 'kasun@investors.lk',
          phone: '0779876543',
          status: 'pending',
          createdAt: DateTime(2026, 12, 6, 14, 15),
        ),
      ];

      await tester.pumpWidget(buildScreen(service: fakeService, pending: pending));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Pending Shareholder Sign-Ups'), findsOneWidget);
      expect(find.text('Kasun Rajapaksha'), findsOneWidget);
      expect(find.text('kasun@investors.lk'), findsOneWidget);
      expect(find.text('0779876543'), findsOneWidget);

      await tester.tap(find.text('Approve'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Approve Shareholder'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '250');
      await tester.pump();
      expect(find.text('Investment Value: LKR 25,000.00'), findsOneWidget);

      await tester.tap(find.text('APPROVE'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(fakeService.lastApproved?.uid, 'inv_001');
      expect(fakeService.lastApprovedShares, 250);
    });

    testWidgets('rejects pending signup cleanly on confirmation', (tester) async {
      tester.view.physicalSize = const Size(720, 1440);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeService = _FakeEquityService();
      final pending = [
        PendingShareholderSignup(
          uid: 'inv_002',
          name: 'Ruwan Silva',
          email: 'ruwan@investors.lk',
          phone: '0775554444',
          status: 'pending',
          createdAt: DateTime(2026, 12, 6, 15, 0),
        ),
      ];

      await tester.pumpWidget(buildScreen(service: fakeService, pending: pending));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Reject'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Reject Sign-Up?'), findsOneWidget);
      await tester.tap(find.text('REJECT'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(fakeService.lastRejected?.uid, 'inv_002');
    });
  });
}
