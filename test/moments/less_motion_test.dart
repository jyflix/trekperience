import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/lantern_painter.dart';
import 'package:trekperience/features/trek/route_painter.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

/// "Reduce motion" is switched on or off while the app is open: with three clicks
/// on the side button of an iPhone, by an automation, or in the settings of the
/// phone with the app put away meanwhile. Nothing may stay half-way.
void main() {
  setUpAll(loadFonts);

  void lessMotion(WidgetTester tester, {required bool on}) {
    tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: on,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  /// How much of [what] can be seen, from 0 to 1.
  double shown(WidgetTester tester, Finder what) => tester
      .widgetList<FadeTransition>(find.ancestor(of: what, matching: find.byType(FadeTransition)))
      .fold(1, (sum, fade) => sum * fade.opacity.value);

  T painter<T extends CustomPainter>(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<T>()
      .single;

  testWidgets('on, while the page of a trek comes in', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.explore, 2);
    hand.app.router.push(Routes.trek('triund')).ignore();
    await frames(tester, 300);
    lessMotion(tester, on: true);
    await letSettle(tester, 4);
    final back = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Back');
    expect(shown(tester, back.last), 1);
    await hand.putDown();
  });

  testWidgets('on, while the page of the permits comes in', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.trek('triund'), 2);
    hand.app.router.push(Routes.permits('triund')).ignore();
    await frames(tester, 300);
    lessMotion(tester, on: true);
    await letSettle(tester, 4);
    expect(shown(tester, find.text('Permits').last), 1);
    await hand.putDown();
  });

  testWidgets('on, while the lantern swings', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    hand.app.router.push(Routes.lantern).ignore();
    await frames(tester, 1500);
    lessMotion(tester, on: true);
    await letSettle(tester, 2);
    expect(painter<LanternPainter>(tester).swing.angle, closeTo(0, .01), reason: 'It hangs still');
    await hand.putDown();
  });

  testWidgets('off, with the map of a route open', (tester) async {
    lessMotion(tester, on: true);
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.route('triund'), 4);
    expect(painter<RoutePainter>(tester).sheet, isNotNull);
    lessMotion(tester, on: false);
    await letSettle(tester, 4);
    expect(painter<RoutePainter>(tester).sheet, isNotNull, reason: 'The land is still there');
    await hand.putDown();
  });
}
