import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/hand.dart';
import '../support/whole_app.dart';

/// Going back on Android 14 and later, where the phone tells the app step by step
/// about the finger that comes in from the edge. The page follows it, and whoever
/// thinks better of it takes the finger out again.
///
/// For iPhones see back_swipe_test.dart: the theme keeps the platform that it was
/// first made for, so the two cannot share a file.
void main() {
  setUpAll(loadFonts);

  /// In from the edge in a third of a second, and out again when they [stay].
  Future<void> gesture(WidgetTester tester, {required bool stay}) async {
    Future<void> tell(String what, [double progress = 0]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(what, {
              'touchOffset': <double>[5, 400],
              'progress': progress,
              'swipeEdge': 0,
            }),
          ),
          (_) {},
        );
    await tell('startBackGesture');
    for (var i = 1; i <= (stay ? 40 : 20); i++) {
      await tester.pump(const Duration(milliseconds: 16));
      await tell('updateBackGestureProgress', .03 * (i <= 20 ? i : 40 - i));
    }
    await tell(stay ? 'cancelBackGesture' : 'commitBackGesture');
    await letSettle(tester, 2);
  }

  Future<Hand> atTheTrek(WidgetTester tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.explore, 2);
    hand.app.router.push(Routes.trek('triund')).ignore();
    await letSettle(tester, 3);
    return hand;
  }

  testWidgets('all the way back', (tester) async {
    final hand = await atTheTrek(tester);
    await gesture(tester, stay: false);
    expect(hand.app.at, Routes.explore);
    await tester.tap(find.bySemanticsLabel(RegExp('Campfire')).last, warnIfMissed: false);
    await letSettle(tester, 2);
    expect(hand.app.at, Routes.campfire, reason: 'The app still hears a finger');
    await hand.putDown();
  });

  testWidgets('half-way back, and then they stay', (tester) async {
    final hand = await atTheTrek(tester);
    await gesture(tester, stay: true);
    expect(hand.app.at, Routes.trek('triund'));
    await tester.tap(find.bySemanticsLabel('Back').last, warnIfMissed: false);
    await letSettle(tester, 2);
    expect(hand.app.at, Routes.explore, reason: 'The app still hears a finger');
    await hand.putDown();
  });
}
