import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/farm_models.dart';
import 'package:wimalasooriya_farm/providers/farm_providers.dart';
import 'package:wimalasooriya_farm/screens/finance_screen.dart';

void main() {
  Widget buildTestApp() {
    final metrics = FarmMetrics(
      currentHenCount: 9420,
      todayEggCount: 7850,
      feedPacketStock: 120,
      unitEggPrice: 42.50,
      updatedAt: DateTime(2026, 12, 5, 10, 0),
    );

    final workers = [
      Worker(
        workerId: 'w1',
        name: 'Bandara Wijesinghe Arachchilage',
        role: 'Senior Delivery Driver',
        monthlySalary: 68500,
        qrPayload: 'w1',
      ),
      Worker(
        workerId: 'w2',
        name: 'Kumara Senanayake Perera',
        role: 'Layer Shed Caretaker',
        monthlySalary: 54000,
        qrPayload: 'w2',
      ),
    ];

    final vehicles = [
      Vehicle(
        vehicleId: 'v1',
        regNumber: 'WP LB-4829',
        vehicleType: 'Refrigerated Lorry',
        makeModel: 'Mitsubishi Canter Long Wheelbase',
        assignedDriverIds: const ['w1'],
        assignedDriverNames: const ['Bandara Wijesinghe Arachchilage'],
      ),
    ];

    final catalogs = <String, List<CatalogItem>>{
      'Feed': [
        CatalogItem(
          name: 'Layer Mash High-Protein Concentrate (50kg)',
          description: 'Premium layer ration with calcium',
        ),
      ],
      'Medicine': [
        CatalogItem(
          name: 'Electrolyte & Vitamin Boost Pack (1kg)',
          description: 'Heat-stress recovery formula',
        ),
      ],
    };

    final transactions = [
      FinancialTransaction(
        id: 't1',
        type: 'income',
        category: 'Eggs',
        amount: 12548900.50,
        description: 'Wholesale egg batch delivery across Kurunegala',
        timestamp: DateTime(2026, 12, 5, 9, 30),
      ),
      FinancialTransaction(
        id: 't2',
        type: 'expense',
        category: 'Vehicle Maintenance',
        amount: 845320.75,
        description: 'Full overhaul & brake system replacement',
        timestamp: DateTime(2026, 12, 4, 15, 0),
      ),
    ];

    final adminUser = AppUser(
      uid: 'admin_1',
      name: 'Wimalasooriya Admin',
      email: 'admin@wimalasooriyafarms.lk',
      role: 'admin',
    );

    return ProviderScope(
      overrides: [
        farmMetricsStreamProvider.overrideWith((ref) => Stream.value(metrics)),
        totalEggsStreamProvider.overrideWith((ref) => Stream.value(48200)),
        transactionsStreamProvider.overrideWith((ref) => Stream.value(transactions)),
        workersStreamProvider.overrideWith((ref) => Stream.value(workers)),
        vehiclesStreamProvider.overrideWith((ref) => Stream.value(vehicles)),
        catalogsStreamProvider.overrideWith((ref) => Stream.value(catalogs)),
        adminNotificationsStreamProvider.overrideWith((ref) => Stream.value(const <FarmNotification>[])),
        monthlyProfitLogsStreamProvider.overrideWith((ref) => Stream.value(const [])),
        currentUserStreamProvider.overrideWith((ref) => Stream.value(adminUser)),
      ],
      child: MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: FinanceScreen(
          onOpenNotifications: () {},
        ),
      ),
    );
  }

  Future<void> pumpAtWidth(WidgetTester tester, double physicalWidth) async {
    tester.view.physicalSize = Size(physicalWidth, 1440);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    for (final tab in ['Salary Payments', 'Maintenance', 'Food & Meds', 'Profit']) {
      final finder = find.text(tab);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Re-open Maintenance and toggle Factory Maintenance as well
    final maintTab = find.text('Maintenance');
    await tester.ensureVisible(maintTab);
    await tester.tap(maintTab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final factoryToggle = find.text('Factory Maintenance');
    await tester.ensureVisible(factoryToggle);
    await tester.tap(factoryToggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('FinanceScreen has zero RenderFlex overflows on 720px-wide SM A045F (360dp)', (tester) async {
    await pumpAtWidth(tester, 720);
  });

  testWidgets('FinanceScreen stacks Maintenance Driver & Odometer cleanly below 330dp (320dp)', (tester) async {
    await pumpAtWidth(tester, 640);
  });
}
