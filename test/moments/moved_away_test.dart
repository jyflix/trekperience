import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/ui/milestone.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/admin/reported_post.dart';
import 'package:trekperience/features/leader/pass_camera.dart';
import 'package:trekperience/features/leader/roster_row.dart';

import '../support/camera.dart';
import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

const _out = 'ba-brahmatal-20270108';

/// A list that closes up while the thumb is on its way. It lands on a row that
/// nobody has looked at, and that row must not hear of it.
void main() {
  setUpAll(loadFonts);

  group('a leader at the jeep ticks off those who come,', () {
    /// The names that are still to come, with nobody here yet. The first of them
    /// stand in the middle of the page.
    Future<Hand> nobodyHere(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: 'u-stanzin');
      await hand.app.go(Routes.roster, 2);
      for (final entry in hand.read(rosterProvider(_out))) {
        if (!entry.checkedIn) continue;
        hand.app.container
            .read(bookingsProvider.notifier)
            .undoCheckIn(entry.booking.id, entry.participant.id);
      }
      await hand.tap(RegExp('^Not here'));
      pageOnTop(tester)!.jumpTo(math.min(pageOnTop(tester)!.maxScrollExtent, 260));
      await letSettle(tester, 1);
      return hand;
    }

    Map<String, Offset> toCome(WidgetTester tester) => {
      for (final row in find.byType(RosterRow).evaluate())
        if ((row.widget as RosterRow).entry case final entry when !entry.checkedIn)
          entry.participant.name: tester.getCenter(
            find.descendant(
              of: find.byElementPredicate((element) => element == row),
              matching: find.byType(RoadStone),
            ),
          ),
    };

    Set<String> here(Hand hand) => {
      for (final entry in hand.read(rosterProvider(_out)))
        if (entry.checkedIn) entry.participant.name,
    };

    for (final (every, still) in [
      (600, false),
      (1000, false),
      (1600, false),
      (2400, false),
      (4000, false),
      (600, true),
      (1000, true),
    ]) {
      testWidgets('one every $every ms${still ? ', without animations' : ''}', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
          disableAnimations: still,
        );
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final hand = await nobodyHere(tester);
        final ticked = <String>{};
        while (ticked.length < 6) {
          // They see who is next, and a quarter of a second later the thumb is there.
          final MapEntry(key: name, value: stone) = toCome(tester).entries
              .firstWhere((one) => one.value.dy > 40 && one.value.dy < 640);
          await frames(tester, 250);
          await press(tester, stone);
          await tester.pump();
          expect(here(hand), ticked..add(name));
          await frames(tester, every - 250 - 48);
        }
        // And nobody who is here stays on the list of those who are not.
        await letSettle(tester, 8);
        expect(find.byType(RosterRow), findsNWidgets(toCome(tester).length));
        await hand.putDown();
      });
    }
  });

  for (final looks in [1400, 1560, 1640]) {
    testWidgets('the roster, and the next one is ticked $looks ms later', (tester) async {
      final hand = await Hand.open(tester, as: 'u-stanzin');
      await hand.app.go(Routes.roster, 2);
      await hand.tap(RegExp('^Not here'));
      final away = [
        for (final entry in hand.read(rosterProvider(_out)))
          if (!entry.checkedIn) entry.participant,
      ];
      expect(away.length, greaterThan(2));
      Offset stoneOf(Participant who) => tester.getCenter(
        find
            .descendant(
              of: find.byWidgetPredicate((w) => w is RosterRow && w.entry.participant.id == who.id),
              matching: find.byType(Pressable),
            )
            .first,
      );
      await press(tester, stoneOf(away[0]));
      await frames(tester, looks);
      // They see the second one here, and a quarter of a second later the thumb
      // is there.
      final aim = stoneOf(away[1]);
      await frames(tester, 250);
      await press(tester, aim);
      await letSettle(tester, 3);
      final here = [
        for (final entry in hand.read(rosterProvider(_out)))
          if (entry.checkedIn) entry.participant.name,
      ];
      expect(here, isNot(contains(away[2].name)), reason: 'Nobody has seen ${away[2].name}');
      await hand.putDown();
    });
  }

  for (final looks in [450, 600, 650]) {
    testWidgets('the desk, and the next report is closed $looks ms later', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      final posts = hand.app.container.read(postsProvider.notifier);
      final more = [
        for (final post in hand.read(feedProvider))
          if (post.kind == PostKind.question && post.reports.isEmpty) post.id,
      ];
      for (final id in more.take(4)) {
        posts.report(id, 'Spam');
      }
      hand.app.signInAs(accountOf(Role.admin));
      await letSettle(tester, 3);
      await hand.app.go(Routes.moderation, 2);
      Set<String> reported() => {for (final post in hand.read(reportedPostsProvider)) post.id};
      final all = reported();
      final order = [
        for (final row in tester.widgetList<ReportedPost>(find.byType(ReportedPost))) row.post.id,
      ];
      Finder keep(String id) => find.descendant(
        of: find.byWidgetPredicate((w) => w is ReportedPost && w.post.id == id),
        matching: find.text('Keep it'),
      );
      await hand.sees('Keep it');
      final page = pageOnTop(tester)!;
      page.jumpTo(page.pixels + tester.getCenter(keep(order.first)).dy - 130);
      await letSettle(tester, 1);
      await press(tester, tester.getCenter(keep(order[0])));
      await frames(tester, looks);
      final aim = tester.getCenter(keep(order[1]));
      await frames(tester, 250);
      await press(tester, aim);
      await letSettle(tester, 3);
      final kept = all.difference(reported());
      expect(kept, contains(order[0]));
      expect(kept, everyElement(isIn(order.take(2))), reason: 'Nobody has looked at any other');
      await hand.putDown();
    });
  }

  testWidgets('the count, and the next one is found while the first name goes', (tester) async {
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
    final second = tester.getCenter(find.text('Found').at(1));
    await press(tester, tester.getCenter(find.text('Found').first));
    await frames(tester, 150);
    await press(tester, second);
    await letSettle(tester, 2);
    final after = hand.read(batchHeadcountsProvider(_out)).first.missing;
    expect(after, contains(before.last), reason: 'Nobody has found ${before.last}');
    await hand.putDown();
  });

  for (final (first, again) in [(300, 200), (250, 250), (600, 250)]) {
    testWidgets('the count, and a name that did not listen after $first ms is tapped again', (
      tester,
    ) async {
      final hand = await Hand.open(tester, as: 'u-stanzin');
      await hand.app.go(Routes.headcount(_out), 2);
      final people = [
        for (final entry in hand.read(rosterProvider(_out)))
          if (entry.checkedIn) entry.participant.name,
      ];
      for (final name in people.skip(4)) {
        await hand.tap(RegExp('^${RegExp.escape(name)}.*not seen yet'));
      }
      await hand.tap('Finish with 4 missing');
      int missing() => hand.read(batchHeadcountsProvider(_out)).first.missing.length;
      await tester.ensureVisible(find.text('Found').first);
      await letSettle(tester, 1);
      await press(tester, tester.getCenter(find.text('Found').first));
      for (final pause in [first, again]) {
        await frames(tester, pause);
        await press(tester, tester.getCenter(find.text('Found').first));
      }
      await letSettle(tester, 1);
      expect(missing(), lessThan(3), reason: 'Two dead taps in a row look like a fault');
      await hand.putDown();
    });
  }

  group('a queue at the road head:', () {
    Future<(WholeApp, TestCamera)> scan(WidgetTester tester) async {
      final camera = TestCamera();
      final began = tester.binding.clock.now();
      final app = await WholeApp.start(
        tester,
        as: 'u-stanzin',
        // The time goes on, for the scanner looks at it.
        clock: () => testNow.add(tester.binding.clock.now().difference(began)),
        overrides: [passCameraProvider.overrideWithValue(() => camera)],
      );
      await letSettle(tester, 3);
      await app.go(Routes.field);
      app.router.push(Routes.scan).ignore();
      await letSettle(tester, 2);
      return (app, camera);
    }

    List<Booking> bookings(WholeApp app) => [
      for (final booking in app.container.read(bookingsProvider))
        if (booking.batchId == _out && !booking.isCancelled) booking,
    ];

    String passOf(WholeApp app, Booking booking) =>
        BoardingPass.of(booking, app.container.read(batchByIdProvider(booking.batchId))!).encode();

    Set<String> hereOf(WholeApp app, Booking booking) =>
        app.container.read(bookingByIdProvider(booking.id))!.checkedInIds.toSet();

    /// Holds [passes] before the camera for [ms], which sees them in turn.
    Future<void> holdUp(WidgetTester tester, TestCamera camera, List<String> passes, int ms) async {
      for (var t = 0; t < ms; t += 96) {
        camera.sees(passes[t ~/ 96 % passes.length]);
        await frames(tester, 96);
      }
    }

    Future<void> putDown(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }

    testWidgets('a pass that is read at last while the keys for its code are open', (tester) async {
      final (app, camera) = await scan(tester);
      final booking = bookings(app).firstWhere((one) => one.checkedInIds.isEmpty);
      // Too dark to read, so the leader opens the keys. Meanwhile they turn their
      // screen up, and the leader closes the keys again.
      await tester.tap(find.text('Type a code instead'));
      await letSettle(tester, 1);
      await holdUp(tester, camera, [passOf(app, booking)], 1000);
      await tester.tapAt(const Offset(195, 120));
      // The pass stays where it is.
      await holdUp(tester, camera, [passOf(app, booking)], 2000);
      expect(find.text('Type the code'), findsNothing);
      expect(hereOf(app, booking), {for (final person in booking.people) person.id});
      await putDown(tester);
    });

    testWidgets('a code is typed for one, and the next holds up their pass meanwhile', (
      tester,
    ) async {
      final (app, camera) = await scan(tester);
      for (final booking in bookings(app)) {
        for (final id in [...booking.checkedInIds]) {
          app.container.read(bookingsProvider.notifier).undoCheckIn(booking.id, id);
        }
      }
      final [typed, next, ...] = bookings(app);
      await tester.tap(find.text('Type a code instead'));
      await letSettle(tester, 1);
      // The first letter is enough, for all the codes of the day are known.
      await tester.tap(find.text(typed.code.split('-').last[0]).hitTestable().last);
      await holdUp(tester, camera, [passOf(app, next)], 1500);
      await tester.tap(button('Use ${typed.code}'));
      await holdUp(tester, camera, [passOf(app, next)], 4000);
      for (final booking in [typed, next]) {
        expect(hereOf(app, booking), {for (final person in booking.people) person.id});
      }
      await putDown(tester);
    });

    for (final late in [60, 200, 300]) {
      testWidgets('the next pass is read $late ms before somebody is ticked off', (tester) async {
        final (app, camera) = await scan(tester);
        final all = bookings(app);
        final next = all.firstWhere((one) => one.checkedInIds.isEmpty);
        final first = all.firstWhere((one) => one.id != next.id && one.checkedInIds.isNotEmpty);
        await holdUp(tester, camera, [passOf(app, first)], 500);
        await letSettle(tester, 2);
        // One of them is not standing there.
        final at = tester.getCenter(find.bySemanticsLabel('${first.people.first.name} is here'));
        camera.sees(passOf(app, next));
        await frames(tester, late);
        await press(tester, at);
        await letSettle(tester, 1);
        expect(hereOf(app, next), {
          for (final person in next.people) person.id,
        }, reason: 'Nobody has said that one of them is not here');
        await putDown(tester);
      });
    }

    testWidgets('two phones side by side count once each', (tester) async {
      final (app, camera) = await scan(tester);
      final two = bookings(app).take(2).toList();
      await holdUp(tester, camera, [for (final one in two) passOf(app, one)], 600);
      await letSettle(tester, 1);
      // The second of them is there still, and one from that party is not.
      final missing = two.last.people.first;
      final tick = find.bySemanticsLabel('${missing.name} is here');
      expect(tick, findsOneWidget);
      await tester.tap(tick);
      await letSettle(tester, 1);
      await holdUp(tester, camera, [for (final one in two) passOf(app, one)], 2000);
      expect(hereOf(app, two.last), isNot(contains(missing.id)), reason: 'The leader has said so');
      await putDown(tester);
    });
  });
}
