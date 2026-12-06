import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/farm_models.dart';
import 'package:wimalasooriya_farm/screens/dashboard_screen.dart';
import 'package:wimalasooriya_farm/services/activity_log_service.dart';
import 'package:wimalasooriya_farm/widgets/scrollable_chart_viewport.dart';

void main() {
  group('Horizontal chart scroll math & bucket builders', () {
    test('computeScrollChartWidth honors viewport min and expands for 60+ points', () {
      expect(
        computeScrollChartWidth(viewportWidth: 300, pointCount: 0, slotWidth: 60),
        300,
      );
      expect(
        computeScrollChartWidth(viewportWidth: 300, pointCount: 1, slotWidth: 60),
        300,
      );
      expect(
        computeScrollChartWidth(viewportWidth: 300, pointCount: 5, slotWidth: 60),
        324,
      );
      expect(
        computeScrollChartWidth(viewportWidth: 300, pointCount: 60, slotWidth: 60),
        3624,
      );
    });

    test('buildProductionBuckets & buildFinancialBuckets handle 0 and 60+ dates', () {
      final now = DateTime(2026, 12, 5, 14, 0);

      // 0 records
      final emptyProd = DashboardScreen.buildProductionBuckets(
        const [],
        'Weekly',
        now: now,
      );
      expect(emptyProd.length, 7);
      expect(emptyProd.every((b) => b.count == 0), isTrue);

      final emptyFin = DashboardScreen.buildFinancialBuckets(
        const [],
        'Weekly',
        now: now,
      );
      expect(emptyFin.length, 7);
      expect(emptyFin.every((b) => b.income == 0 && b.expense == 0), isTrue);

      // 60+ dates spanning 2+ months
      final logs = List<EggLogEntry>.generate(
        65,
        (i) => EggLogEntry(
          id: 'e_$i',
          producedCount: 1000 + i,
          soldCount: 0,
          timestamp: now.subtract(Duration(days: i)),
          loggedBy: 'Staff',
        ),
      );
      final monthlyBuckets = DashboardScreen.buildProductionBuckets(
        logs,
        'Monthly',
        now: now,
      );
      expect(monthlyBuckets.length, 30);
      expect(monthlyBuckets.last.label, 'Dec 5');

      final txs = List<FinancialTransaction>.generate(
        65,
        (i) => FinancialTransaction(
          id: 't_$i',
          type: i.isEven ? 'income' : 'expense',
          category: 'Eggs',
          amount: 5000.0 + i,
          description: 'Tx $i',
          timestamp: now.subtract(Duration(days: i)),
        ),
      );
      final yearlyFin = DashboardScreen.buildFinancialBuckets(
        txs,
        'Yearly',
        now: now,
      );
      expect(yearlyFin.length, greaterThanOrEqualTo(4));
      expect(yearlyFin.last.label, 'Dec 26');
    });

    testWidgets('HorizontalScrollableChartViewport pins Y-axis and auto-scrolls to latest', (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HorizontalScrollableChartViewport(
              height: 240,
              minY: 0,
              maxY: 100,
              yInterval: 25,
              yLabelBuilder: (v) => '${v.round()}k',
              pointCount: 30,
              slotWidth: 60,
              scrollKey: 'test_30',
              isDark: true,
              chartBuilder: (plotWidth) => SizedBox(
                width: plotWidth,
                height: 200,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text('Oldest'), Text('Latest')],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Y-axis ticks remain pinned & visible
      expect(find.text('100k'), findsOneWidget);
      expect(find.text('0k'), findsOneWidget);

      // ScrollController positioned at rightmost (maxScrollExtent > 0)
      final scrollable = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(scrollable.controller!.offset, greaterThan(0));
      expect(
        scrollable.controller!.offset,
        scrollable.controller!.position.maxScrollExtent,
      );
    });
  });

  group('SupportChat & ActivityLog null-safe parsing', () {
    test('SupportChat.fromMap and SupportMessage.fromMap default safely', () {
      final chat = SupportChat.fromMap({
        'title': 'Delivery Team',
        'unreadByAdmin': 3,
      }, 'chat_1');
      expect(chat.chatId, 'chat_1');
      expect(chat.category, 'internal');
      expect(chat.status, 'open');
      expect(chat.isResolved, isFalse);
      expect(chat.unreadByAdmin, 3);
      expect(chat.participantIds, isEmpty);

      final msg = SupportMessage.fromMap({
        'text': 'Truck left at 7am',
      }, 'msg_1');
      expect(msg.messageId, 'msg_1');
      expect(msg.senderName, 'User');
      expect(msg.senderRole, 'admin');
      expect(msg.text, 'Truck left at 7am');
      expect(msg.isRead, isFalse);
    });

    test('ActivityLogEntry.fromMap parses partial legacy/sparse data safely', () {
      final entry = ActivityLogEntry.fromMap({
        'action': 'egg_sale_recorded',
        'category': 'Finance',
        'title': 'Egg Sale Recorded',
        'description': 'Sold 100 eggs',
        'metadata': {'count': 100},
      }, 'log_1');

      expect(entry.id, 'log_1');
      expect(entry.category, 'Finance');
      expect(entry.performedByName, 'Admin');
      expect(entry.metadata?['count'], 100);
    });
  });
}
