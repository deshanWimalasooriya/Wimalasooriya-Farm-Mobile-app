import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';

enum LoyaltyBadgeSize {
  small(22.0, 11.5),
  medium(34.0, 17.5),
  large(50.0, 25.0);

  final double dimension;
  final double iconSize;

  const LoyaltyBadgeSize(this.dimension, this.iconSize);
}

String normalizeLoyaltyTier(String? rawTier) {
  final lower = (rawTier ?? '').trim().toLowerCase();
  switch (lower) {
    case 'bronze':
      return 'Bronze';
    case 'silver':
      return 'Silver';
    case 'gold':
      return 'Gold';
    case 'platinum':
      return 'Platinum';
    default:
      return 'Starter';
  }
}

Color loyaltyTierAccentColor(String? rawTier) {
  switch (normalizeLoyaltyTier(rawTier)) {
    case 'Platinum':
      return const Color(0xFF94A3B8);
    case 'Gold':
      return AppColors.darkPrimaryGold;
    case 'Silver':
      return const Color(0xFFCBD5E1);
    case 'Bronze':
      return const Color(0xFFC68B59);
    case 'Starter':
    default:
      return const Color(0xFF4ADE80);
  }
}

/// Executive brushed-metallic octagonal shield emblem representing the
/// customer's Loyalty Tier (`Starter`, `Bronze`, `Silver`, `Gold`, `Platinum`).
class LoyaltyBadgeIcon extends StatelessWidget {
  final String? tier;
  final LoyaltyBadgeSize size;

  const LoyaltyBadgeIcon({
    super.key,
    required this.tier,
    this.size = LoyaltyBadgeSize.medium,
  });

  ({
    List<Color> gradientColors,
    Color ringColor,
    Color iconColor,
    IconData icon,
  }) _specFor(String normalized) {
    switch (normalized) {
      case 'Platinum':
        return (
          gradientColors: const [
            Color(0xFF1E293B),
            Color(0xFFCBD5E1),
            Color(0xFF475569),
          ],
          ringColor: const Color(0xFFE2E8F0),
          iconColor: const Color(0xFF0F172A),
          icon: Icons.diamond_rounded,
        );
      case 'Gold':
        return (
          gradientColors: const [
            Color(0xFF926311),
            Color(0xFFF3D06B),
            Color(0xFFB6811E),
          ],
          ringColor: const Color(0xFFFEF08A),
          iconColor: const Color(0xFF422006),
          icon: Icons.workspace_premium_rounded,
        );
      case 'Silver':
        return (
          gradientColors: const [
            Color(0xFF64748B),
            Color(0xFFE2E8F0),
            Color(0xFF94A3B8),
          ],
          ringColor: const Color(0xFFF8FAFC),
          iconColor: const Color(0xFF1E293B),
          icon: Icons.shield_rounded,
        );
      case 'Bronze':
        return (
          gradientColors: const [
            Color(0xFF7C4627),
            Color(0xFFC68B59),
            Color(0xFF8F5432),
          ],
          ringColor: const Color(0xFFFDBA74),
          iconColor: const Color(0xFF3B1A08),
          icon: Icons.star_rounded,
        );
      case 'Starter':
      default:
        return (
          gradientColors: const [
            Color(0xFF334155),
            Color(0xFF166534),
            Color(0xFF1E293B),
          ],
          ringColor: const Color(0xFF86EFAC),
          iconColor: const Color(0xFFDCFCE7),
          icon: Icons.eco_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeLoyaltyTier(tier);
    final spec = _specFor(normalized);
    final dim = size.dimension;

    return SizedBox(
      width: dim,
      height: dim,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(dim, dim),
            painter: _MetallicCrestPainter(
              gradientColors: spec.gradientColors,
              ringColor: spec.ringColor,
            ),
          ),
          Icon(
            spec.icon,
            size: size.iconSize,
            color: spec.iconColor,
          ),
        ],
      ),
    );
  }
}

class _MetallicCrestPainter extends CustomPainter {
  final List<Color> gradientColors;
  final Color ringColor;

  const _MetallicCrestPainter({
    required this.gradientColors,
    required this.ringColor,
  });

  Path _buildOctagonPath(Size size, double inset) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = (math.min(size.width, size.height) / 2) - inset;
    final path = Path();
    const sides = 8;
    const startAngle = -math.pi / 2 + math.pi / 8;

    for (int i = 0; i < sides; i++) {
      final angle = startAngle + (2 * math.pi * i / sides);
      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outerPath = _buildOctagonPath(size, 1.0);
    final rect = Offset.zero & size;

    // Soft neutral drop shadow
    canvas.drawShadow(
      outerPath,
      Colors.black.withValues(alpha: 0.28),
      3.5,
      false,
    );

    // Brushed metallic gradient fill
    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: gradientColors,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawPath(outerPath, fillPaint);

    // Crisp outer border
    final outerStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = ringColor.withValues(alpha: 0.72);
    canvas.drawPath(outerPath, outerStroke);

    // Delicate 1px inner metallic highlight ring
    final innerPath = _buildOctagonPath(size, math.max(2.5, size.width * 0.08));
    final innerStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Colors.white.withValues(alpha: 0.42);
    canvas.drawPath(innerPath, innerStroke);
  }

  @override
  bool shouldRepaint(covariant _MetallicCrestPainter oldDelegate) {
    return oldDelegate.ringColor != ringColor ||
        oldDelegate.gradientColors != gradientColors;
  }
}
