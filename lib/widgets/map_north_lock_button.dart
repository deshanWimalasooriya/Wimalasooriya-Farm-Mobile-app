import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/theme/app_colors.dart';

/// Builds [InteractionOptions] that block two-finger rotation when [isNorthLocked]
/// is true while keeping pinch-zoom and pan/drag enabled.
InteractionOptions northLockInteractionOptions(bool isNorthLocked) {
  return InteractionOptions(
    flags: isNorthLocked
        ? (InteractiveFlag.all & ~InteractiveFlag.rotate)
        : InteractiveFlag.all,
  );
}

/// Safely resets the map rotation to True North (`0.0°`), catching any
/// uninitialized-controller errors when tapped before the map finishes mounting.
bool safeRotateMapToNorth(MapController? controller) {
  if (controller == null) return false;
  try {
    controller.rotate(0.0);
    return true;
  } catch (_) {
    return false;
  }
}

/// Safely moves the map camera to [center] and [zoom].
bool safeMoveMap(MapController? controller, LatLng center, double zoom) {
  if (controller == null) return false;
  try {
    controller.move(center, zoom);
    return true;
  } catch (_) {
    return false;
  }
}

/// Executive floating overlay toggle button for locking/unlocking map rotation
/// to True North (`0°`).
class MapNorthLockButton extends StatelessWidget {
  final bool isNorthLocked;
  final VoidCallback onToggle;

  const MapNorthLockButton({
    super.key,
    required this.isNorthLocked,
    required this.onToggle,
  });

  static const String lockedTooltip = 'North Locked (Tap to unlock rotation)';
  static const String unlockedTooltip = 'Free Rotate (Tap to lock North)';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const lockedGreen = Color(0xFF16A34A);
    const lockedLightGreen = Color(0xFF22C55E);

    final bgColor = isNorthLocked
        ? lockedGreen.withValues(alpha: 0.94)
        : (isDark
            ? const Color(0xFF0B1B3D).withValues(alpha: 0.90)
            : Colors.white.withValues(alpha: 0.94));
    final borderColor = isNorthLocked
        ? lockedLightGreen
        : (isDark ? Colors.white24 : AppColors.lightCardBorder);
    final fgColor = isNorthLocked
        ? Colors.white
        : (isDark ? Colors.white70 : AppColors.lightNavy);

    return Tooltip(
      message: isNorthLocked ? lockedTooltip : unlockedTooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: borderColor,
                width: isNorthLocked ? 1.8 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.24),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  isNorthLocked ? Icons.explore_rounded : Icons.explore_outlined,
                  color: fgColor,
                  size: 22,
                ),
                Positioned(
                  top: 4,
                  right: 5,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isNorthLocked
                          ? const Color(0xFF052E16)
                          : (isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF1F5F9)),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isNorthLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                      size: 9,
                      color: isNorthLocked
                          ? const Color(0xFF86EFAC)
                          : (isDark ? Colors.white60 : Colors.black54),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 3,
                  child: Text(
                    'N',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                      color: fgColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
