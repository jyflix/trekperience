import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/community/compose_screen.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

/// On an iPhone a page follows the finger that swipes it away from the edge. See
/// back_gesture_test.dart for Android.
void main() {
  setUpAll(loadFonts);

  void iPhone(String what, Future<void> Function(WidgetTester tester) test) =>
      testWidgets(what, (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          await test(tester);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

  /// A thumb from the edge across the screen, in half a second.
  Future<TestGesture> swipe(WidgetTester tester) =>
      carry(tester, const Offset(5, 560), const Offset(256, 0), ms: 512);

  Future<Hand> atTheStory(WidgetTester tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.campfire, 2);
    hand.app.router.push(Routes.compose).ignore();
    await letSettle(tester, 2);
    return hand;
  }

  iPhone('the page follows the thumb, and is gone when it is lifted', (tester) async {
    final hand = await atTheStory(tester);
    final thumb = await swipe(tester);
    expect(tester.getTopLeft(find.byType(ComposeScreen)).dx, greaterThan(200));
    await thumb.up();
    await letSettle(tester, 3);
    expect(find.byType(ComposeScreen), findsNothing);
    await tester.tap(find.bySemanticsLabel(RegExp('^Explore')).last, warnIfMissed: false);
    await letSettle(tester, 2);
    expect(hand.app.at, Routes.explore, reason: 'The app still hears a finger');
    await hand.putDown();
  });

  // The page of a story that has just been shared leaves by itself as well, 940 ms
  // after "Share".
  for (final after in [160, 560, 720]) {
    iPhone('swiped back $after ms after "Share it at the fire"', (tester) async {
      final hand = await atTheStory(tester);
      await tester.enterText(find.byType(TextField), 'Knee deep above the tea stall.');
      await letSettle(tester, 1);
      await press(tester, tester.getCenter(find.text('Share it at the fire')));
      await frames(tester, after);
      await (await swipe(tester)).up();
      await letSettle(tester, 3);
      expect(tester.takeException(), isNull);
      expect(hand.app.at, Routes.campfire);
      expect(find.byType(ComposeScreen), findsNothing, reason: 'They are back at the fire');
      await hand.putDown();
    });
  }
}
