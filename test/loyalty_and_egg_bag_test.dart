import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/farm_models.dart';
import 'package:wimalasooriya_farm/screens/dashboard_screen.dart';

void main() {
  group('Loyalty tier & Egg Bag calculation', () {
    test('calculateLoyaltyTier maps all thresholds accurately', () {
      expect(calculateLoyaltyTier(0), 'None');
      expect(calculateLoyaltyTier(-5), 'None');
      expect(calculateLoyaltyTier(1), 'Bronze');
      expect(calculateLoyaltyTier(999), 'Bronze');
      expect(calculateLoyaltyTier(1000), 'Silver');
      expect(calculateLoyaltyTier(4999), 'Silver');
      expect(calculateLoyaltyTier(5000), 'Gold');
      expect(calculateLoyaltyTier(14999), 'Gold');
      expect(calculateLoyaltyTier(15000), 'Platinum');
      expect(calculateLoyaltyTier(50000), 'Platinum');
    });

    test('computeEggBagDelta handles partial orders with carry-over accurately', () {
      // 30 eggs from 0 -> 0 bag eggs, 30 carry-over
      final first = computeEggBagDelta(currentCarryOver: 0, purchasedEggs: 30);
      expect(first.earnedBagEggs, 0);
      expect(first.newCarryOver, 30);

      // +80 eggs from 30 carry-over -> 110 total -> 1 bag egg, 10 carry-over
      final second = computeEggBagDelta(
        currentCarryOver: first.newCarryOver,
        purchasedEggs: 80,
      );
      expect(second.earnedBagEggs, 1);
      expect(second.newCarryOver, 10);

      // +290 eggs from 10 carry-over -> 300 total -> 3 bag eggs, 0 carry-over
      final third = computeEggBagDelta(
        currentCarryOver: second.newCarryOver,
        purchasedEggs: 290,
      );
      expect(third.earnedBagEggs, 3);
      expect(third.newCarryOver, 0);
    });
  });

  group('Null-safe Firestore model parsing', () {
    test('AppUser.fromMap defaults missing loyalty fields safely', () {
      final user = AppUser.fromMap({
        'name': 'Ragama Store',
        'email': 'store@example.com',
        'role': 'Customer',
      }, 'cust_1');

      expect(user.loyaltyPoints, 0);
      expect(user.lifetimeEggsPurchased, 0);
      expect(user.loyaltyTier, 'None');
      expect(user.eggBagBalance, 0);
      expect(user.eggBagCarryOver, 0);
      expect(user.totalEggBagClaimed, 0);
    });

    test('AppUser.fromMap infers loyaltyTier when missing but lifetime > 0', () {
      final user = AppUser.fromMap({
        'name': 'Gampaha Traders',
        'lifetimeEggsPurchased': 5200,
        'loyaltyPoints': 5200,
        'eggBagBalance': 52,
      }, 'cust_2');

      expect(user.loyaltyTier, 'Gold');
      expect(user.eggBagBalance, 52);
    });

    test('CustomerOrder.fromMap parses legacy order without loyalty fields', () {
      final order = CustomerOrder.fromMap({
        'customerId': 'cust_1',
        'quantity': 150,
        'unitPrice': 40,
        'totalPrice': 6000,
        'status': 'Pending',
      }, 'ord_1');

      expect(order.loyaltyCredited, isFalse);
      expect(order.earnedBagEggs, 0);
    });

    test('EggBagClaim.fromMap parses pending claim cleanly', () {
      final claim = EggBagClaim.fromMap({
        'customerId': 'cust_1',
        'customerName': 'Ragama Bakery',
        'claimedCount': 5,
        'status': 'pending',
      }, 'claim_1');

      expect(claim.claimId, 'claim_1');
      expect(claim.isPending, isTrue);
      expect(claim.isFulfilled, isFalse);
      expect(claim.claimedCount, 5);
    });

    test('FinancialTransaction.fromMap handles optional saleDescription safely', () {
      final legacy = FinancialTransaction.fromMap({
        'type': 'income',
        'category': 'Eggs',
        'amount': 4000,
        'description': 'Egg Sales (100 eggs @ Rs. 40.00)',
      }, 'tx_old');
      expect(legacy.saleDescription, isNull);

      final updated = FinancialTransaction.fromMap({
        'type': 'income',
        'category': 'Eggs',
        'amount': 4000,
        'description': 'Egg Sales (100 eggs @ Rs. 40.00)',
        'saleDescription': 'Sold to Ragama Bakery',
      }, 'tx_new');
      expect(updated.saleDescription, 'Sold to Ragama Bakery');
    });
  });

  group('Dashboard Financial Comparison scale helper', () {
    test('scales across 1s, 10s, 100s, and 1000s cleanly', () {
      final m1 = DashboardScreen.computeFinancialScaleMetrics(
        totalIncome: 25000,
        totalExpense: 10000,
        scaleFactor: 1,
      );
      expect(m1.scaledIncome, 25000);
      expect(m1.scaledExpense, 10000);

      final m10 = DashboardScreen.computeFinancialScaleMetrics(
        totalIncome: 25000,
        totalExpense: 10000,
        scaleFactor: 10,
      );
      expect(m10.scaledIncome, 2500);
      expect(m10.scaledExpense, 1000);

      final m100 = DashboardScreen.computeFinancialScaleMetrics(
        totalIncome: 25000,
        totalExpense: 10000,
        scaleFactor: 100,
      );
      expect(m100.scaledIncome, 250);
      expect(m100.scaledExpense, 100);

      final m1000 = DashboardScreen.computeFinancialScaleMetrics(
        totalIncome: 25000,
        totalExpense: 10000,
        scaleFactor: 1000,
      );
      expect(m1000.scaledIncome, 25);
      expect(m1000.scaledExpense, 10);
    });

    test('guards against zero, negative, and invalid scale values', () {
      final empty = DashboardScreen.computeFinancialScaleMetrics(
        totalIncome: 0,
        totalExpense: -500,
        scaleFactor: 0,
      );
      expect(empty.safeScale, 1000);
      expect(empty.scaledIncome, 0);
      expect(empty.scaledExpense, 0);
      expect(empty.maxY, greaterThan(0));
      expect(empty.interval, greaterThanOrEqualTo(1.0));
    });
  });
}
