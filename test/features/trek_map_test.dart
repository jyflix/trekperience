import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/features/trek/route_bar.dart';
import 'package:trekperience/features/trek/route_land.dart';
import 'package:trekperience/features/trek/route_map_screen.dart';
import 'package:trekperience/features/trek/route_painter.dart';
import 'package:trekperience/features/trek/route_sheet.dart';
import 'package:trekperience/features/trek/route_sketch.dart';
import 'package:trekperience/features/trek/walk_plan.dart';

import '../support/app.dart';

final _map = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is RoutePainter);

RoutePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_map).painter! as RoutePainter;

/// How far the land falls short of the window on its worst side.
double _bare(WidgetTester tester) {
  final painter = _painter(tester), size = tester.getSize(_map);
  final land = painter.sheet!.land.bounds;
  final a = painter.camera.toScreen(land.topLeft, size);
  final b = painter.camera.toScreen(land.bottomRight, size);
  return [a.dx, a.dy, size.width - b.dx, size.height - b.dy].reduce((x, y) => x > y ? x : y);
}

Color _groundOf(WidgetTester tester, Finder of) {
  final box = tester.widget<AnimatedContainer>(
    find.descendant(of: of, matching: find.byType(AnimatedContainer)).first,
  );
  return (box.decoration! as BoxDecoration).color!;
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  setUpAll(loadFonts);

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('the land fills the map from edge to edge at ${size.width.round()}', (
      tester,
    ) async {
      for (final id in [
        'goechala',
        'gokarna-coast',
        'rajmachi',
        'double-decker-root-bridge',
        'kashmir-great-lakes',
      ]) {
        await pumpScreen(tester, RouteMapScreen(trekId: id), size: size);
        await letSettle(tester);
        expect(_bare(tester), lessThan(.5), reason: '$id, with the walker');
        await tester.tap(find.bySemanticsLabel('See the whole route'));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(_bare(tester), lessThan(.5), reason: '$id, going up');
        }
        await letSettle(tester);
        expect(_bare(tester), lessThan(.5), reason: '$id, from afar');
        await tester.dragFrom(tester.getCenter(_map).translate(0, -40), const Offset(-200, 120));
        await letSettle(tester);
        expect(_bare(tester), lessThan(.5), reason: '$id, pushed aside');
        // On a low map the button stands among the chips, where no name goes.
        if (_painter(tester).keepFree case final free?) {
          final button = tester.getRect(find.byType(RoundAction).first);
          expect(free.shift(tester.getTopLeft(_map)), button, reason: 'no name under the button');
        }
      }
    });
  }

  testWidgets('it does so with less motion too, and on a tablet that is turned', (tester) async {
    await pumpScreen(tester, const RouteMapScreen(trekId: 'goechala'), still: true);
    await tester.tap(find.bySemanticsLabel('See the whole route'));
    await letSettle(tester, 1);
    expect(_bare(tester), lessThan(.5), reason: 'with less motion');

    const flat = Size(1194, 834), upright = Size(834, 1194);
    for (final (before, after) in [(flat, upright), (upright, flat)]) {
      await pumpScreen(tester, const RouteMapScreen(trekId: 'goechala'), size: before);
      await letSettle(tester);
      await tester.tap(find.bySemanticsLabel('See the whole route'));
      await letSettle(tester);
      tester.view.physicalSize = after * tester.view.devicePixelRatio;
      await letSettle(tester, 1);
      expect(_bare(tester), lessThan(.5), reason: 'turned to $after');
      final painter = _painter(tester), size = tester.getSize(_map);
      final head = painter.camera.toScreen(painter.sketch.bounds.deflate(190).topCenter, size);
      expect(head.dy, greaterThan(RoutePainter.coveredAbove - 30), reason: 'all of it in $after');
    }
  });

  test('no sheet has more points than its triangles can name', () {
    for (final trek in catalogTreks.take(3)) {
      for (final (w, h) in const [(900.0, 1900.0), (4300.0, 3400.0), (9000.0, 9000.0)]) {
        final sketch = RouteSketch(WalkPlan.of(trek), seed: trek.scene.seed);
        final land = RouteLand(
          sketch,
          trek,
          bounds: Rect.fromCenter(center: sketch.bounds.center, width: w, height: h),
        );
        expect(land.cols * land.rows, lessThan(65536), reason: trek.id);
      }
    }
  });

  testWidgets('what floats over the map at night can be told from the land', (tester) async {
    await pumpScreen(tester, const RouteMapScreen(trekId: 'rajmachi'), dark: true);
    await letSettle(tester);
    final land = RouteSheet.paper(night: true);
    final chips = find.byType(LayerChips);
    Finder chip(int n) => find.descendant(of: chips, matching: find.byType(MergeSemantics)).at(n);
    expect(_contrast(_groundOf(tester, chip(0)), land), greaterThan(3));
    final lit = _groundOf(tester, chip(0));
    await tester.tap(find.bySemanticsLabel('Camps on the map'));
    await letSettle(tester);
    expect(_groundOf(tester, chip(0)), isNot(lit), reason: 'off looks different from on');
    final edge = tester
        .widgetList<DecoratedBox>(
          find.ancestor(of: find.byType(RoundAction).first, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .where((box) => box.border != null);
    expect(edge, isNotEmpty, reason: 'the round button has an edge');
  });
}
