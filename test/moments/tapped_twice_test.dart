import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/discover/fold.dart';
import 'package:trekperience/features/leader/reading_stone.dart';
import 'package:trekperience/features/prepare/lesson_end.dart';
import 'package:trekperience/features/sky/sight_card.dart';
import 'package:trekperience/features/trail/recap_screen.dart';
import 'package:trekperience/features/trek/route_painter.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

const _out = 'ba-brahmatal-20270108';

/// A thumb that taps twice, from habit or because it shakes with cold. By the
/// second tap the first has brought something else under it.
void main() {
  setUpAll(loadFonts);

  Offset at(WidgetTester tester, String words) =>
      tester.getCenter(find.text(words).hitTestable().first);

  group('what comes up under the thumb is not pressed:', () {
    testWidgets('the next name, when one of the missing is found', (tester) async {
      final hand = await Hand.open(tester, as: 'u-stanzin');
      await hand.app.go(Routes.headcount(_out), 2);
      final people = [
        for (final entry in hand.read(rosterProvider(_out)))
          if (entry.checkedIn) entry.participant.name,
      ];
      for (final name in people.skip(3)) {
        await hand.tap(RegExp('^${RegExp.escape(name)}.*not seen yet'));
      }
      await hand.tap('Finish with 3 missing');
      final before = hand.read(batchHeadcountsProvider(_out)).first.missing;
      await tester.ensureVisible(find.text('Found').first);
      await letSettle(tester, 1);
      await pressTwice(tester, at(tester, 'Found'), pause: 80);
      await letSettle(tester, 2);
      final after = hand.read(batchHeadcountsProvider(_out)).first.missing;
      expect(after, before.skip(1), reason: 'Only ${before.first} has been found');
      await hand.putDown();
    });

    testWidgets('"On to the next", when somebody with a severe headache is saved', (tester) async {
      final hand = await Hand.open(
        tester,
        as: 'u-stanzin',
        clock: () => DateTime(2027, 1, 9, 18, 5),
      );
      await hand.app.go(Routes.health(_out), 2);
      final stones = find.byType(ReadingStone).hitTestable();
      await tester.drag(stones.first, const Offset(0, -30));
      await tester.drag(stones.last, const Offset(0, 30));
      await letSettle(tester, 1);
      for (final answer in ['No to all four', 'Headache, severe']) {
        await tester.ensureVisible(find.bySemanticsLabel(answer));
        await letSettle(tester, 1);
        await tester.tap(find.bySemanticsLabel(answer));
        await letSettle(tester, 1);
      }
      final save = find.textContaining(RegExp('^Save ')).hitTestable();
      final name = tester.widget<Text>(save).data!.substring('Save '.length);
      await pressTwice(tester, tester.getCenter(save), pause: 300);
      await letSettle(tester, 2);
      expect(hand.read(batchHealthProvider(_out)).first.needsAttention, isTrue);
      expect(find.text('Look at $name again').hitTestable(), findsOneWidget);
      await hand.putDown();
    });

    testWidgets('"Yes, throw it away", and the flag that goes up', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      LiveTrek walk() => hand.read(liveTrekProvider);
      await walkToHarihar(hand);

      await pressTwice(tester, at(tester, 'Pause'));
      await letSettle(tester, 2);
      expect(walk().phase, LivePhase.paused);
      await hand.hold('Finish the walk', const Duration(milliseconds: 1400));
      await letSettle(tester, 1);
      await pressTwice(tester, at(tester, 'Throw it away'));
      await letSettle(tester, 2);
      expect(walk().isOn, isTrue, reason: 'The second look was never given');
      await hand.systemBack();

      await pressTwice(tester, at(tester, 'Go on'));
      await letSettle(tester, 2);
      expect(walk().phase, LivePhase.running);
      await hand.tap('Simulated pace');
      await hand.tap('Simulated pace');
      await letSettle(tester, 15);
      await pressTwice(tester, at(tester, 'Plant the flag'));
      await frames(tester, 1200);
      expect(find.byType(RecapScreen), findsNothing, reason: 'The flag is not up yet');
      await hand.putDown();
    });

    testWidgets('"Send it to an admin", on the last page of the studio', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.organiser));
      hand.read(studioDraftProvider.notifier).put(wholeTrek.copyWith(step: StudioStep.scene));
      hand.app.router.push(Routes.studio).ignore();
      await letSettle(tester, 2);
      await pressTwice(tester, at(tester, 'Next: send'));
      await letSettle(tester, 2);
      expect(
        hand.read(approvalsProvider).where((a) => a.trekId?.contains('test-ridge') ?? false),
        isEmpty,
        reason: 'They have not even seen the last page yet',
      );
      expect(find.text('Send it to an admin'), findsOneWidget);
      await hand.putDown();
    });

    testWidgets('"Call 112", when they say that they are not safe yet', (tester) async {
      final rung = listenToTheDialler();
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.sos).ignore();
      await letSettle(tester, 2);
      await press(tester, tester.getCenter(find.byType(HoldToConfirm)), holds: 3600);
      await letSettle(tester, 4);
      await hand.tap('I am safe');
      await pressTwice(tester, at(tester, 'Not yet'));
      await frames(tester, 600);
      expect(rung, isEmpty);
      // It is where it was, for whoever means it.
      await hand.tap(RegExp('^Call 112'));
      expect(rung, hasLength(1));
      await hand.putDown();
    });

    testWidgets('"Start the signal", before anybody has read what it does', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.go(Routes.lantern, 3);
      await pressTwice(tester, at(tester, 'Distress'), pause: 240);
      await letSettle(tester, 2);
      expect(find.text('Start the signal'), findsOneWidget);
      expect(find.text('Stop the signal'), findsNothing);
      await hand.putDown();
    });

    testWidgets('a state in the list, on the helplines', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.helplines).ignore();
      await letSettle(tester, 2);
      final before = hand.heard();
      await pressTwice(tester, at(tester, 'Another place'), pause: 300);
      await letSettle(tester, 2);
      expect(find.byType(BottomSheet), findsOneWidget);
      await hand.systemBack();
      expect(hand.heard(), before, reason: 'Nobody has chosen another one');
      await hand.putDown();
    });

    testWidgets('the payment of the next one, when somebody has paid', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      final booking = hand
          .read(bookingsProvider.notifier)
          .book(
            batchId: 'ba-brahmatal-20270225',
            people: const [
              Participant(name: 'Ananya Deshmukh', age: 29, isSelf: true),
              Participant(name: 'Neha Kulkarni', age: 30),
              Participant(name: 'Rohit Shah', age: 31),
              Participant(name: 'Farhan Ali', age: 32),
            ],
          );
      final people = [for (final person in booking.people) person.id];
      hand
          .read(expensesProvider.notifier)
          .add(
            groupId: booking.id,
            title: 'Jeep from Kathgodam',
            amountInr: 5600,
            paidBy: people.first,
            among: people,
          );
      hand.app.router.push(Routes.split(booking.id)).ignore();
      await letSettle(tester, 2);
      List<Settlement> open() => settle(hand.read(expensesForProvider(booking.id)), people);
      expect(open(), hasLength(3));
      await tester.ensureVisible(find.text('Mark as paid').first);
      await letSettle(tester, 1);
      await pressTwice(tester, at(tester, 'Mark as paid'), pause: 80);
      await letSettle(tester, 2);
      expect(open(), hasLength(2), reason: 'One of three has paid');
      await hand.putDown();
    });

    testWidgets('the cross of the next permit', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.organiser));
      hand
          .read(studioDraftProvider.notifier)
          .put(
            const StudioDraft(
              name: 'Test Ridge',
              step: StudioStep.safety,
              permits: [
                Permit(name: 'Camera pass', where: 'At the gate'),
                Permit(name: 'Forest permit', where: 'Range office, Sankri'),
                Permit(name: 'Inner Line Permit', where: 'District office, Uttarkashi'),
              ],
            ),
          );
      hand.app.router.push(Routes.studio).ignore();
      await letSettle(tester, 2);
      await hand.sees('Camera pass');
      final cross = find.byWidgetPredicate(
        (widget) => widget is RoundAction && widget.label == 'Remove Camera pass',
      );
      await tester.ensureVisible(cross);
      await letSettle(tester, 1);
      await pressTwice(tester, tester.getCenter(cross));
      await letSettle(tester, 2);
      expect(
        [for (final permit in hand.read(studioDraftProvider).permits) permit.name],
        ['Forest permit', 'Inner Line Permit'],
      );
      await hand.putDown();
    });

    testWidgets('"Give up my seat", when they have just taken one', (tester) async {
      final me = accountOf(Role.member);
      final hand = await Hand.open(tester, as: me);
      hand.app.router.push(Routes.buddies).ignore();
      await letSettle(tester, 2);
      await hand.sees('Take a seat');
      await tester.ensureVisible(find.text('Take a seat').hitTestable().first);
      await letSettle(tester, 1);
      int seats() =>
          hand.read(postsProvider).where((post) => post.buddy?.joined.contains(me) ?? false).length;
      final before = seats();
      await pressTwice(tester, at(tester, 'Take a seat'), pause: 80);
      await letSettle(tester, 2);
      expect(seats(), before + 1, reason: 'They want to come along');
      await hand.putDown();
    });

    testWidgets('the way out of a lesson, when its stone is painted', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      final lesson = lessons.first;
      hand.app.router.push(Routes.lesson(lesson.id)).ignore();
      await letSettle(tester, 2);
      for (var i = 1; i < lesson.cards.length; i++) {
        await hand.tap('Next card');
      }
      await hand.tap('Start the quiz');
      for (final (i, question) in lesson.quiz.indexed) {
        await hand.tap(question.options[question.answer]);
        if (i + 1 < lesson.quiz.length) await hand.tap('Go on');
      }
      await pressTwice(tester, at(tester, 'Paint the stone'));
      await letSettle(tester, 2);
      expect(find.byType(LessonEnd), findsOneWidget, reason: 'Nobody has read the result');
      await hand.putDown();
    });

    testWidgets('the button to go back, of the page below', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      for (final page in [Routes.trek('goechala'), Routes.permits('goechala')]) {
        hand.app.router.push(page).ignore();
        await letSettle(tester, 2);
      }
      await pressTwice(tester, tester.getCenter(button('Back').first), pause: 300);
      await letSettle(tester, 2);
      expect(hand.app.at, Routes.trek('goechala'), reason: 'One page, and not two');
      await hand.putDown();
    });
  });

  for (final (who, page, words) in [
    (Role.leader, Routes.roster, 'Change batch'),
    (Role.member, Routes.campfire, 'More about this post'),
  ]) {
    testWidgets('the sheet behind "$words" stays open', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(who));
      await hand.app.go(page, 2);
      final there = find
          .byWidgetPredicate((w) => w is Pressable && (w.label ?? '').contains(words))
          .hitTestable();
      await pressTwice(tester, tester.getCenter(there.first));
      await letSettle(tester, 1);
      expect(find.byType(BottomSheet), findsOne, reason: 'They have asked for it');
      // A tap beside it, later on, closes it as ever.
      await press(tester, const Offset(195, 30));
      await letSettle(tester, 1);
      expect(find.byType(BottomSheet), findsNothing);
      await hand.putDown();
    });
  }

  group('two taps are what they mean:', () {
    for (final pause in [100, 250, 420]) {
      testWidgets('a month to stay away in, $pause ms', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.organiser));
        hand
            .read(studioDraftProvider.notifier)
            .put(wholeTrek.copyWith(step: StudioStep.months, best: {4, 5}));
        hand.app.router.push(Routes.studio).ignore();
        await letSettle(tester, 2);
        await hand.sees(RegExp('Tap a month once if it is good, twice'));
        await tester.ensureVisible(find.text('Jul'));
        await letSettle(tester, 1);
        await pressTwice(tester, at(tester, 'Jul'), pause: pause);
        await letSettle(tester, 1);
        expect(hand.read(studioDraftProvider).avoid, {7});
        await hand.putDown();
      });
    }

    for (final pause in [100, 200, 300]) {
      testWidgets('half a litre of water, $pause ms', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.member));
        await walkToHarihar(hand);
        await pressTwice(tester, at(tester, 'Drink'), pause: pause);
        await letSettle(tester, 1);
        expect(hand.read(liveTrekProvider).waterMl, 500);
        await hand.putDown();
      });
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      // In the lower half of the line the handle of the cursor comes up under the
      // finger with the first tap.
      for (final (pause, low) in [(90, 0.0), (160, 8.0), (240, 0.0)]) {
        testWidgets('a word they have written, ${platform.name}, $pause ms', (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          final hand = await Hand.open(tester, as: accountOf(Role.member));
          hand.app.router.push(Routes.compose).ignore();
          await letSettle(tester, 2);
          final field = find.byType(EditableText).hitTestable().first;
          await tester.enterText(field, 'Snow above the camp today');
          // They have put the keyboard away.
          tester.testTextInput.hide();
          await letSettle(tester, 1);
          final text = tester.state<EditableTextState>(field);
          final line = text.renderEditable;
          final word = line.getLocalRectForCaret(const TextPosition(offset: 7)).center;
          await pressTwice(tester, line.localToGlobal(word + Offset(0, low)), pause: pause);
          await letSettle(tester, 1);
          final TextEditingValue(:selection, text: story) = text.textEditingValue;
          debugDefaultTargetPlatformOverride = null;
          expect(selection.textInside(story).trim(), 'above');
          await hand.putDown();
        });
      }
    }
  });

  group('a picture that moves is asked once:', () {
    testWidgets('the map of India, for a stone that stands for many', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.go(Routes.explore, 2);
      await hand.tap('Map');
      await letSettle(tester, 3);
      IndiaMap map() => tester.widget<IndiaMap>(find.byType(IndiaMap));
      final box = tester.getRect(find.byType(IndiaMap));
      final trek = hand.read(liveTreksProvider).firstWhere((one) => one.id == 'brahmatal');
      final stone =
          box.topLeft + MapView(box.size, map().padding, null).placeOf(trek) - const Offset(0, 13);
      final before = map().focus;
      await pressTwice(tester, stone, pause: 300);
      await letSettle(tester, 3);
      expect(map().focus, before, reason: 'It has come closer, and stepped back again');
      await hand.putDown();
    });

    testWidgets('the map of a route, for a stone on the way', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.route('goechala')).ignore();
      await letSettle(tester, 5);
      await hand.tap('See the whole route');
      await letSettle(tester, 2);
      final map = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is RoutePainter);
      final painter = tester.widget<CustomPaint>(map).painter! as RoutePainter;
      final box = tester.getRect(map), stone = painter.stones[3];
      await pressTwice(
        tester,
        box.topLeft +
            painter.camera.toScreen(stone.place.at, box.size) +
            stone.aside -
            const Offset(0, 13),
      );
      await letSettle(tester, 4);
      final walker = tester.getSemantics(find.bySemanticsLabel('Walk along the route')).value;
      expect(walker.replaceAll('\u00a0', ' '), startsWith('20 km of '));
      await hand.putDown();
    });

    testWidgets('the night sky, for the brightest star', (tester) async {
      final hand = await Hand.open(
        tester,
        as: accountOf(Role.member),
        clock: () => DateTime(2027, 1, 9, 20, 30),
      );
      hand.app.router.push(Routes.sky('kedarkantha')).ignore();
      await letSettle(tester, 2);
      await pressTwice(tester, const Offset(160, 420));
      await letSettle(tester, 3);
      expect(tester.widget<SightCard>(find.byType(SightCard)).sight.id, 'lubdhaka');
      await hand.putDown();
    });
  });
}
