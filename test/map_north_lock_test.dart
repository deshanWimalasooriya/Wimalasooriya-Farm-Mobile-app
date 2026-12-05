import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wimalasooriya_farm/widgets/map_north_lock_button.dart';

void main() {
  group('North Lock InteractionOptions & safe controller guards', () {
    test('blocks rotation when locked while keeping zoom and pan enabled', () {
      final locked = northLockInteractionOptions(true);
      expect(locked.flags & InteractiveFlag.rotate, 0);
      expect(locked.flags & InteractiveFlag.pinchZoom, isNonZero);
      expect(locked.flags & InteractiveFlag.drag, isNonZero);
      expect(locked.flags & InteractiveFlag.doubleTapZoom, isNonZero);

      final unlocked = northLockInteractionOptions(false);
      expect(unlocked.flags, InteractiveFlag.all);
      expect(unlocked.flags & InteractiveFlag.rotate, isNonZero);
    });

    test('safeRotateMapToNorth and safeMoveMap handle null or unattached controller without throwing', () {
      expect(safeRotateMapToNorth(null), isFalse);
      expect(safeMoveMap(null, const LatLng(7.4863, 80.3623), 11.5), isFalse);

      final unattached = MapController();
      expect(() => safeRotateMapToNorth(unattached), returnsNormally);
      expect(safeRotateMapToNorth(unattached), isFalse);
      expect(
        () => safeMoveMap(unattached, const LatLng(7.4863, 80.3623), 11.5),
        returnsNormally,
      );
      expect(
        safeMoveMap(unattached, const LatLng(7.4863, 80.3623), 11.5),
        isFalse,
      );
      unattached.dispose();
    });
  });

  group('MapNorthLockButton widget', () {
    testWidgets('renders locked UI, tooltip, and triggers toggle callback', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapNorthLockButton(
              isNorthLocked: true,
              onToggle: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.explore_rounded), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.text('N'), findsOneWidget);
      expect(
        find.byTooltip(MapNorthLockButton.lockedTooltip),
        findsOneWidget,
      );

      await tester.tap(find.byType(MapNorthLockButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('renders unlocked UI and tooltip', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapNorthLockButton(
              isNorthLocked: false,
              onToggle: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.explore_outlined), findsOneWidget);
      expect(find.byIcon(Icons.lock_open_rounded), findsOneWidget);
      expect(find.text('N'), findsOneWidget);
      expect(
        find.byTooltip(MapNorthLockButton.unlockedTooltip),
        findsOneWidget,
      );
    });
  });
}
