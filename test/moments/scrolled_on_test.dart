import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/community/shabash.dart';
import 'package:trekperience/features/discover/stage_parts.dart';
import 'package:trekperience/features/prepare/packing_rows.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

/// A finger that comes down twice in one place and means something else each time.
/// It taps and then scrolls, or it stops a list and then taps. Somebody who knows
/// the app does that within a third of a second.
void main() {
  setUpAll(loadFonts);

  group('a thumb taps, and scrolls on from there:', () {
    for (final (what, path, from, those) in [
      ('a Shabash at the fire', Routes.campfire, 600.0, find.byType(ShabashButton).hitTestable()),
      ('the heart of a trek', Routes.explore, 300.0, button('Save ')),
    ]) {
      for (final later in [120, 300]) {
        testWidgets('$what, $later ms later', (tester) async {
          final hand = await Hand.open(tester, as: accountOf(Role.member));
          await hand.app.go(path, 3);
          final page = pageOnTop(tester)!..jumpTo(from);
          await letSettle(tester, 1);
          final at = inReach(tester, those);
          await press(tester, at);
          await frames(tester, later);
          await stroke(tester, at, const Offset(0, -240));
          await letSettle(tester, 2);
          expect(page.pixels, greaterThan(from + 150));
          await hand.putDown();
        });
      }
    }

    for (final later in [240, 400]) {
      testWidgets('a trek, which is open $later ms later', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.member));
        await hand.app.go(Routes.explore, 2);
        final at = tester.getCenter(find.byType(TrekStone).hitTestable().first);
        await press(tester, at);
        await frames(tester, later);
        await stroke(tester, at, const Offset(0, -160));
        await frames(tester, 48);
        expect(hand.app.at, startsWith('/trek/'));
        expect(pageOnTop(tester)!.pixels, greaterThan(60));
        await hand.putDown();
      });
    }

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('a filter, with a ${kind.name}', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.member));
        await hand.app.go(Routes.explore, 2);
        await hand.tap('Filters');
        await letSettle(tester, 1);
        final chips = find.byType(PickChip).hitTestable();
        final chip = tester.getCenter(chips.at(chips.evaluate().length ~/ 2));
        final page = pageOnTop(tester)!, before = page.pixels;
        if (kind == PointerDeviceKind.mouse) {
          final mouse = TestPointer(61, kind)..hover(chip);
          await tester.sendEventToBinding(mouse.down(chip));
          await frames(tester, 64);
          await tester.sendEventToBinding(mouse.up());
          await frames(tester, 200);
          await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
        } else {
          await press(tester, chip);
          await frames(tester, 200);
          await stroke(tester, chip, const Offset(0, -160));
        }
        await frames(tester, 64);
        expect(page.pixels, greaterThan(before + 60));
        await hand.putDown();
      });
    }
  });

  group('a list is thrown and stopped with the thumb, and then', () {
    for (final later in [150, 300]) {
      testWidgets('the trek under it is opened, $later ms later', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.member));
        await hand.app.go(Routes.explore, 3);
        final page = pageOnTop(tester)!;
        await tester.fling(
          find.byType(CustomScrollView).hitTestable().first,
          const Offset(0, -260),
          1800,
        );
        await frames(tester, 500);
        expect(page.isScrollingNotifier.value, isTrue);
        final at = inReach(tester, find.byType(RoadsideStone));
        await press(tester, at, holds: 80);
        await frames(tester, later);
        expect(page.isScrollingNotifier.value, isFalse, reason: 'The first tap stops it');
        expect(hand.app.at, Routes.explore);
        await press(tester, at);
        await letSettle(tester, 2);
        expect(hand.app.at, startsWith('/trek/'));
        await hand.putDown();
      });
    }

    for (final later in [200, 500]) {
      testWidgets('the thing under it is packed, $later ms later', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.member));
        hand.app.router.push(Routes.packing('kedarkantha')).ignore();
        await letSettle(tester, 3);
        final page = pageOnTop(tester)!;
        await tester.flingFrom(const Offset(200, 600), const Offset(0, -260), 1800);
        await frames(tester, 250);
        expect(page.isScrollingNotifier.value, isTrue);
        const at = Offset(200, 480);
        await press(tester, at);
        expect(page.isScrollingNotifier.value, isFalse);
        final row = find
            .byType(PackRow)
            .evaluate()
            .firstWhere(
              (row) => tester.getRect(find.byElementPredicate((e) => e == row)).contains(at),
            );
        await frames(tester, later);
        await press(tester, at);
        await letSettle(tester, 1);
        expect(hand.read(packingProvider('kedarkantha')).packed, [(row.widget as PackRow).item.id]);
        await hand.putDown();
      });
    }

    // Somebody in a hurry does not wait to see whether it has worked.
    testWidgets('the helpline under it is rung with five quick taps', (tester) async {
      final rung = listenToTheDialler();
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.helplines).ignore();
      await letSettle(tester, 3);
      final page = pageOnTop(tester)!;
      await tester.fling(
        find.byType(CustomScrollView).hitTestable().last,
        const Offset(0, -200),
        1500,
      );
      await frames(tester, 450);
      expect(page.isScrollingNotifier.value, isTrue);
      await press(tester, const Offset(195, 250), holds: 80);
      await frames(tester, 200);
      final number = [
        for (final element in find.byType(Pressable).hitTestable().evaluate())
          tester.getCenter(find.byElementPredicate((e) => e == element)),
      ].firstWhere((at) => (at.dy - 250).abs() < 24);
      for (var i = 0; i < 5; i++) {
        await press(tester, number);
        await frames(tester, 150);
      }
      await letSettle(tester, 1);
      expect(rung, isNotEmpty);
      await hand.putDown();
    });
  });
}
