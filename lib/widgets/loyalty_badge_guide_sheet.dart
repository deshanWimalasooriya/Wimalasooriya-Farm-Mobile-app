import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';
import 'loyalty_badge_icon.dart';

class _LoyaltyTierDefinition {
  final String name;
  final int minEggs;
  final int? maxEggs;
  final String subtitle;
  final String requirementLabel;
  final String trayHint;

  const _LoyaltyTierDefinition({
    required this.name,
    required this.minEggs,
    this.maxEggs,
    required this.subtitle,
    required this.requirementLabel,
    required this.trayHint,
  });
}

const List<_LoyaltyTierDefinition> _loyaltyTierCatalog = [
  _LoyaltyTierDefinition(
    name: 'Bronze',
    minEggs: 1,
    maxEggs: 999,
    subtitle: 'Valued Member',
    requirementLabel: '1 – 999 Lifetime Eggs',
    trayHint: 'Starts on 1st completed order',
  ),
  _LoyaltyTierDefinition(
    name: 'Silver',
    minEggs: 1000,
    maxEggs: 4999,
    subtitle: 'Regular Buyer',
    requirementLabel: '1,000 – 4,999 Lifetime Eggs',
    trayHint: '~34+ trays total',
  ),
  _LoyaltyTierDefinition(
    name: 'Gold',
    minEggs: 5000,
    maxEggs: 14999,
    subtitle: 'Trusted Partner',
    requirementLabel: '5,000 – 14,999 Lifetime Eggs',
    trayHint: '~167+ trays total',
  ),
  _LoyaltyTierDefinition(
    name: 'Platinum',
    minEggs: 15000,
    maxEggs: null,
    subtitle: 'Elite Farm VIP',
    requirementLabel: '15,000+ Lifetime Eggs',
    trayHint: '~500+ trays total',
  ),
];

/// Opens the modal bottom sheet explaining Loyalty Points, Badge Tiers, and
/// the 1-per-100 Egg Bag carry-over system.
Future<void> showLoyaltyBadgeGuideSheet(
  BuildContext context, {
  int? lifetimeEggsPurchased,
  String? currentTier,
  int? eggBagBalance,
  int? eggBagCarryOver,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => LoyaltyBadgeGuideSheet(
      lifetimeEggsPurchased: lifetimeEggsPurchased,
      currentTier: currentTier,
      eggBagBalance: eggBagBalance,
      eggBagCarryOver: eggBagCarryOver,
    ),
  );
}

class LoyaltyBadgeGuideSheet extends StatelessWidget {
  final int? lifetimeEggsPurchased;
  final String? currentTier;
  final int? eggBagBalance;
  final int? eggBagCarryOver;

  const LoyaltyBadgeGuideSheet({
    super.key,
    this.lifetimeEggsPurchased,
    this.currentTier,
    this.eggBagBalance,
    this.eggBagCarryOver,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? const Color(0xFF0F1D3A) : Colors.white;
    final cardBg = isDark ? AppColors.darkCardSurface : const Color(0xFFF8FAFC);
    final borderCol =
        isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder;
    final intFmt = NumberFormat('#,##0');

    final safeLifetime =
        (lifetimeEggsPurchased != null && lifetimeEggsPurchased! > 0)
            ? lifetimeEggsPurchased!
            : (lifetimeEggsPurchased ?? 0);
    final hasCustomerStats = lifetimeEggsPurchased != null;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: surfaceBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(
              color: AppColors.darkPrimaryGold.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black26,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  LoyaltyBadgeIcon(
                    tier: currentTier ?? 'Gold',
                    size: LoyaltyBadgeSize.medium,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Loyalty & Badge Guide',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : AppColors.lightNavy,
                          ),
                        ),
                        Text(
                          'Points, Lifetime Tiers & 1-per-100 Egg Bag',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: isDark ? Colors.white70 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: borderCol),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Live Customer Banner (when opened from a shop/customer profile)
                    if (hasCustomerStats) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 18),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E2920)
                              : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF1F513B)
                                : const Color(0xFF86EFAC),
                          ),
                        ),
                        child: Row(
                          children: [
                            LoyaltyBadgeIcon(
                              tier: currentTier,
                              size: LoyaltyBadgeSize.medium,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Current Status: ${normalizeLoyaltyTier(currentTier)}',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF065F46),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${intFmt.format(safeLifetime)} Lifetime Eggs'
                                    '${eggBagBalance != null ? ' • $eggBagBalance Free Eggs Ready' : ''}',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                      color: isDark
                                          ? const Color(0xFF6EE7B7)
                                          : const Color(0xFF047857),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // SECTION A: How It Works
                    _sectionTitle('HOW IT WORKS', isDark),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        children: [
                          _howItWorksStep(
                            stepNumber: '1',
                            icon: Icons.egg_alt_outlined,
                            title: 'Order Eggs & Earn Points',
                            body:
                                'Every completed egg order earns 1 Loyalty Point per egg delivered.',
                            isDark: isDark,
                          ),
                          const Divider(height: 20, color: Colors.white12),
                          _howItWorksStep(
                            stepNumber: '2',
                            icon: Icons.trending_up_rounded,
                            title: 'Unlock Higher Badges',
                            body:
                                'Your badge automatically upgrades with Lifetime Eggs Purchased — badges never downgrade.',
                            isDark: isDark,
                          ),
                          const Divider(height: 20, color: Colors.white12),
                          _howItWorksStep(
                            stepNumber: '3',
                            icon: Icons.card_giftcard_rounded,
                            title: 'Fill Your Egg Bag',
                            body:
                                'Earn 1 Free Egg for every 100 eggs purchased. Leftover eggs carry over cleanly until hitting 100.',
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // SECTION B: All Badge Tiers
                    _sectionTitle('LOYALTY BADGE TIERS', isDark),
                    const SizedBox(height: 10),
                    ...List.generate(_loyaltyTierCatalog.length, (idx) {
                      final tier = _loyaltyTierCatalog[idx];
                      final accent = loyaltyTierAccentColor(tier.name);

                      final bool isUnlocked;
                      final bool isCurrent;
                      if (!hasCustomerStats) {
                        isUnlocked = false;
                        isCurrent = false;
                      } else {
                        isUnlocked = safeLifetime >= tier.minEggs;
                        isCurrent = isUnlocked &&
                            (tier.maxEggs == null ||
                                safeLifetime <= tier.maxEggs!);
                      }

                      final nextTarget = tier.maxEggs != null
                          ? tier.maxEggs! + 1
                          : null;
                      final remainingToNext = (isCurrent && nextTarget != null)
                          ? (nextTarget - safeLifetime).clamp(0, nextTarget)
                          : null;
                      final double? currentTierProgress =
                          (isCurrent && nextTarget != null)
                              ? ((safeLifetime - tier.minEggs) /
                                      (nextTarget - tier.minEggs))
                                  .clamp(0.0, 1.0)
                              : null;

                      final eggsNeededToUnlock =
                          (!isUnlocked && hasCustomerStats)
                              ? (tier.minEggs - safeLifetime)
                              : null;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isCurrent
                                ? const Color(0xFF22C55E)
                                : borderCol,
                            width: isCurrent ? 1.6 : 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                LoyaltyBadgeIcon(
                                  tier: tier.name,
                                  size: LoyaltyBadgeSize.large,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: double.infinity,
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          alignment:
                                              WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              tier.name,
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: accent,
                                              ),
                                            ),
                                            if (hasCustomerStats)
                                              _statusPill(
                                                isCurrent: isCurrent,
                                                isUnlocked: isUnlocked,
                                                eggsToGo: eggsNeededToUnlock,
                                                intFmt: intFmt,
                                                isDark: isDark,
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        tier.subtitle,
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white70
                                              : AppColors.lightNavy,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${tier.requirementLabel} • ${tier.trayHint}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (isCurrent &&
                                currentTierProgress != null &&
                                remainingToNext != null) ...[
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: currentTierProgress,
                                  minHeight: 7,
                                  backgroundColor: isDark
                                      ? Colors.black.withValues(alpha: 0.35)
                                      : const Color(0xFFE2E8F0),
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF22C55E),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${intFmt.format(remainingToNext)} eggs remaining to reach ${_loyaltyTierCatalog[idx + 1].name}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                  color: const Color(0xFF22C55E),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),

                    if (hasCustomerStats && safeLifetime == 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Starter (0 Lifetime Eggs): Complete your first order to unlock Bronze.',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ),

                    const SizedBox(height: 12),

                    // SECTION C: Egg Bag Quick Example
                    _sectionTitle('EGG BAG QUICK EXAMPLE', isDark),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.darkPrimaryGold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              AppColors.darkPrimaryGold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.lightbulb_outline_rounded,
                            color: AppColors.darkPrimaryGold,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Buy 60 eggs today (carry-over = 60) + 40 eggs next week = 100 eggs → 1 Free Egg is automatically added to your Egg Bag!',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                                color: isDark
                                    ? Colors.white
                                    : AppColors.lightNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, bool isDark) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.0,
        color: isDark ? AppColors.darkPrimaryGold : AppColors.lightNavy,
      ),
    );
  }

  Widget _howItWorksStep({
    required String stepNumber,
    required IconData icon,
    required String title,
    required String body,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.darkPrimaryGold.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppColors.darkPrimaryGold.withValues(alpha: 0.45),
            ),
          ),
          child: Icon(icon, color: AppColors.darkPrimaryGold, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$stepNumber. $title',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.lightNavy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statusPill({
    required bool isCurrent,
    required bool isUnlocked,
    required int? eggsToGo,
    required NumberFormat intFmt,
    required bool isDark,
  }) {
    if (isCurrent) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF16A34A),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          'Current Tier',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }
    if (isUnlocked) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF22C55E).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: const Color(0xFF22C55E).withValues(alpha: 0.55),
          ),
        ),
        child: const Text(
          'Unlocked ✓',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF22C55E),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        eggsToGo != null
            ? 'Locked • ${intFmt.format(eggsToGo)} to go'
            : 'Locked',
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: isDark ? Colors.white60 : Colors.black54,
        ),
      ),
    );
  }
}
