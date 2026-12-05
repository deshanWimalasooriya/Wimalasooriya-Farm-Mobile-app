import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/utils/phone_call_helper.dart';
import 'package:wimalasooriya_farm/widgets/loyalty_badge_guide_sheet.dart';
import 'package:wimalasooriya_farm/widgets/loyalty_badge_icon.dart';

void main() {
  group('PhoneCallHelper.sanitizePhone', () {
    test('normalizes international and local Sri Lankan formats', () {
      expect(PhoneCallHelper.sanitizePhone('+94 76-103-1853'), '+94761031853');
      expect(PhoneCallHelper.sanitizePhone(' (077) 123 4567 '), '0771234567');
      expect(PhoneCallHelper.sanitizePhone('011-234-5678'), '0112345678');
    });

    test('returns null for missing, blank, or malformed numbers', () {
      expect(PhoneCallHelper.sanitizePhone(null), isNull);
      expect(PhoneCallHelper.sanitizePhone(''), isNull);
      expect(PhoneCallHelper.sanitizePhone('   '), isNull);
      expect(PhoneCallHelper.sanitizePhone('12345'), isNull);
      expect(PhoneCallHelper.sanitizePhone('not-a-phone'), isNull);
    });

    testWidgets('shows friendly snackbar when phone number is unavailable', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => PhoneCallHelper.callNumber(ctx, ''),
                child: const Text('Call'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Call'));
      await tester.pump();
      expect(find.text('Phone number not available'), findsOneWidget);
    });
  });

  group('LoyaltyBadgeIcon & LoyaltyBadgeGuideSheet', () {
    testWidgets('renders all 5 tier badge icons cleanly across sizes', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                LoyaltyBadgeIcon(tier: 'None', size: LoyaltyBadgeSize.small),
                LoyaltyBadgeIcon(tier: 'Bronze', size: LoyaltyBadgeSize.medium),
                LoyaltyBadgeIcon(tier: 'Silver', size: LoyaltyBadgeSize.medium),
                LoyaltyBadgeIcon(tier: 'Gold', size: LoyaltyBadgeSize.large),
                LoyaltyBadgeIcon(tier: 'Platinum', size: LoyaltyBadgeSize.large),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.eco_rounded), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
      expect(find.byIcon(Icons.shield_rounded), findsOneWidget);
      expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);
      expect(find.byIcon(Icons.diamond_rounded), findsOneWidget);
    });

    testWidgets('renders Badge Guide sheet on 360dp viewport with live tier status', (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LoyaltyBadgeGuideSheet(
              lifetimeEggsPurchased: 1500,
              currentTier: 'Silver',
              eggBagBalance: 15,
              eggBagCarryOver: 0,
            ),
          ),
        ),
      );

      expect(find.text('Loyalty & Badge Guide'), findsOneWidget);
      expect(find.text('Current Status: Silver'), findsOneWidget);
      expect(find.text('Unlocked ✓'), findsOneWidget);
      expect(find.text('Current Tier'), findsOneWidget);
      expect(find.text('3,500 eggs remaining to reach Gold'), findsOneWidget);
      expect(
        find.textContaining('Buy 60 eggs today (carry-over = 60)'),
        findsOneWidget,
      );
    });
  });
}
