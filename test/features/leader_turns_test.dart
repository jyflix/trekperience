import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/reach_tiles.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/briefing_screen.dart';
import 'package:trekperience/features/leader/code_pad.dart';
import 'package:trekperience/features/leader/field_screen.dart';
import 'package:trekperience/features/leader/incident_screen.dart';
import 'package:trekperience/features/leader/leader_batches.dart';
import 'package:trekperience/features/leader/leader_today_screen.dart';
import 'package:trekperience/features/leader/reading_stone.dart';
import 'package:trekperience/features/leader/roster_screen.dart';
import 'package:trekperience/features/leader/scan_screen.dart';
import 'package:trekperience/features/leader/today_ahead.dart';

import '../support/whole_app.dart';

const _stanzin = 'u-stanzin';

/// Out on the trail on the day of the tests, and the one after it.
const _out = 'ba-brahmatal-20270108', _next = 'ba-brahmatal-20270115';
final _evening = DateTime(2027, 1, 9, 17, 10);

/// What happens when one batch, one round or one page gives way to the next.
void main() {
  setUpAll(loadFonts);

  List<RoomMessage> pinned(ProviderContainer read) => [
    for (final message in read.read(roomProvider(_out)))
      if (message.pinned) message,
  ];

  group('a briefing in their own words', () {
    const mine = 'Kal subah 5 baje niklenge. Warm gloves, full bottles.';

    Future<void> write(WidgetTester tester, String words) async {
      await _reach(tester, find.text('Change the wording'));
      await _tap(tester, find.text('Change the wording'));
      await _reach(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), words);
      await letSettle(tester, 1);
    }

    testWidgets('is pinned once, whatever the words are', (tester) async {
      final read = await pumpScreen(
        tester,
        const BriefingScreen(batchId: _out),
        as: _stanzin,
        now: _evening,
      );
      final before = pinned(read).length;
      await write(tester, mine);
      expect(find.textContaining('Your own pages go by the wheel: 7:00 am.'), findsOneWidget);
      // A second tap comes before the page has answered the first.
      await tester.tap(find.text('Pin it in the room'));
      await tester.tap(find.text('Pin it in the room'));
      await letSettle(tester, 2);
      expect(pinned(read), hasLength(before + 1));
      final told = read.read(noticesProvider).length;
      expect(pinned(read).last.text, mine);
      expect(pinned(read).last.briefing?.day, 3);
      expect(find.text('Pin it in the room'), findsNothing);
      expect(find.text('Open the room'), findsOneWidget);
      expect(find.textContaining('Pinned in the room'), findsOneWidget);
      expect(read.read(noticesProvider), hasLength(told));

      // And the next version takes its place.
      await letSettle(tester, 4);
      await _tap(tester, find.text('Write it again'));
      await _tap(tester, find.text('Pin the new version'));
      await letSettle(tester, 2);
      expect(pinned(read), hasLength(before + 1));
      expect(pinned(read).last.text, startsWith('Day 3'));
    });

    testWidgets('is still there after looking something up', (tester) async {
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => _evening);
      await app.go(Routes.briefing(_out), 2);
      await _tap(tester, find.bySemanticsLabel('15 minutes earlier'));
      await write(tester, mine);
      await app.go(Routes.field, 2);
      await app.go(Routes.briefing(_out), 2);
      expect(find.text('6:45 am'), findsOneWidget);
      await _reach(tester, find.text(mine));
      // Somebody else who signs in on this phone does not find it.
      app.signInAs('u-meera');
      await app.go(Routes.home, 2);
      await app.go(Routes.briefing(_out), 2);
      expect(find.text(mine), findsNothing);
    });

    testWidgets('keeps the words added to the plan too', (tester) async {
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => _evening);
      await app.go(Routes.briefing(_out), 2);
      await _reach(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Hot poha first.');
      await letSettle(tester, 1);
      await app.go(Routes.field, 2);
      await app.go(Routes.briefing(_out), 2);
      await _reach(tester, find.byType(TextField));
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Hot poha first.');
      await tester.tap(find.text('Pin it in the room'));
      await letSettle(tester, 2);
      expect(pinned(app.container).last.text, contains('Hot poha first.'));
    });
  });

  group('the roster', () {
    testWidgets('shows everyone again when the batch changes', (tester) async {
      final read = await pumpScreen(tester, const RosterScreen(), as: _stanzin, tab: Routes.roster);
      await _tap(tester, find.textContaining('To watch'));
      read.read(chosenBatchProvider.notifier).choose(_next);
      await letSettle(tester);
      expect(find.text('Nobody to watch'), findsNothing);
      expect(find.text(read.read(rosterProvider(_next)).first.participant.name), findsWidgets);
    });

    testWidgets('and when the trek is closed while they watch somebody', (tester) async {
      final read = await pumpScreen(tester, const RosterScreen(), as: _stanzin, tab: Routes.roster);
      await _tap(tester, find.textContaining('To watch'));
      expect(find.text('Aditya Mohanty'), findsNothing);
      read.read(chosenBatchProvider.notifier).choose(_out);
      read.read(batchesProvider.notifier).setStatus(_out, BatchStatus.completed);
      await letSettle(tester);
      expect(find.text('Nobody to watch'), findsNothing);
      expect(find.text('Aditya Mohanty'), findsWidgets);
    });
  });

  group('a camera that was refused', () {
    testWidgets('is asked for once, and starts when the settings allow it', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      var asked = 0, started = 0, allowed = false;
      final messenger = tester.binding.defaultBinaryMessenger;
      Future<void> life(AppLifecycleState state) => messenger.handlePlatformMessage(
        'flutter/lifecycle',
        const StringCodec().encodeMessage(state.toString()),
        (_) {},
      );
      const scanner = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');
      messenger.setMockMethodCallHandler(scanner, (call) async {
        switch (call.method) {
          case 'state':
            return allowed ? 1 : 2;
          case 'request':
            asked++;
            // The phone's question covers the page for a moment.
            await life(AppLifecycleState.inactive);
            await Future<void>.delayed(const Duration(milliseconds: 50));
            Timer.run(() => life(AppLifecycleState.resumed));
            return false;
          case 'start':
            started++;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(scanner, null));

      await pumpScreen(tester, const ScanScreen(), as: _stanzin);
      await letSettle(tester, 5);
      expect(asked, 1);

      Future<void> away() async {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          await life(state);
        }
        await letSettle(tester, 1);
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          await life(state);
        }
        await letSettle(tester, 2);
      }

      await away();
      expect((asked, started), (1, 0), reason: 'a refusal holds');
      allowed = true;
      await away();
      expect((asked, started), (1, 1));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('a health round', () {
    testWidgets('that is open at four in the afternoon is finished as it was begun', (
      tester,
    ) async {
      var now = testNow;
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => now);
      app.container.read(healthProvider);
      now = DateTime(2027, 1, 10, 15, 57);
      app.container.invalidate(todayProvider);
      await app.go(Routes.health(_out), 2);
      final stones = find.byType(ReadingStone).hitTestable();
      await tester.tap(stones.first);
      await tester.tap(stones.last);
      await letSettle(tester, 1);
      expect(find.text('Ask the four questions'), findsOneWidget);
      final name = find.text('Midday round');
      expect(name, findsWidgets);

      now = DateTime(2027, 1, 10, 16, 1);
      await tester.pump(const Duration(seconds: 31));
      await letSettle(tester, 1);
      expect(find.text('Ask the four questions'), findsOneWidget);
      expect(name, findsWidgets);

      // Left and opened again it is the evening's, with what was entered.
      await app.go(Routes.field, 2);
      await app.go(Routes.health(_out), 2);
      expect(find.text('Evening round'), findsWidgets);
      expect(find.text('Ask the four questions'), findsOneWidget);

      // But not for ever.
      await app.go(Routes.field, 2);
      now = DateTime(2027, 1, 11, 6, 30);
      await app.go(Routes.health(_out), 2);
      expect(find.text('Morning round'), findsWidgets);
      expect(find.text('Ask the four questions'), findsNothing);
    });

    testWidgets('that lies open all night makes way for the next', (tester) async {
      var now = DateTime(2027, 1, 9, 21);
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => now);
      await app.go(Routes.health(_out), 2);
      expect(find.text('Evening round'), findsWidgets);
      now = DateTime(2027, 1, 10, 6, 30);
      await tester.pump(const Duration(seconds: 31));
      await letSettle(tester, 1);
      expect(find.text('Morning round'), findsWidgets);
    });
  });

  group('a batch nobody marked as started', () {
    testWidgets('stays with its leader until they have closed it', (tester) async {
      const id = 'ba-guru-shikhar-20270116';
      var now = testNow;
      final app = await WholeApp.start(tester, as: 'u-sayali', clock: () => now);
      final read = app.container;
      read.read(bookingsProvider);
      void day(DateTime time) {
        now = time;
        read.invalidate(todayProvider);
      }

      day(DateTime(2027, 1, 16, 8));
      for (final entry in read.read(rosterProvider(id))) {
        read.read(bookingsProvider.notifier).checkIn(entry.booking.id, entry.participant.id);
      }
      day(DateTime(2027, 1, 17, 9));
      await app.go(Routes.home, 3);
      expect(find.text('Did you walk?'), findsOneWidget);
      await _tap(tester, find.text('Close the trek'));
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('The trek is closed'), findsOneWidget);
      // A tap beside the sheet just before it goes by itself. Home is the last
      // page there is: without it nothing would be left.
      await tester.tapAt(const Offset(195, 60));
      await letSettle(tester, 2);
      expect(find.byType(SlideToConfirm), findsNothing);
      expect(find.byType(LeaderTodayScreen), findsOneWidget);
      expect(read.read(batchByIdProvider(id))!.status, BatchStatus.completed);
      expect(
        {for (final booking in read.read(batchBookingsProvider(id))) booking.status},
        {BookingStatus.completed},
      );
      await letSettle(tester);
      expect(find.text('Did you walk?'), findsNothing);
    });
  });

  group('the batch before was never closed', () {
    Future<ProviderContainer> late(WidgetTester tester, Widget screen, DateTime then) async {
      var now = testNow;
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => now);
      final read = app.container;
      read.read(bookingsProvider);
      now = then;
      read.invalidate(todayProvider);
      app.router.go(Routes.home);
      await letSettle(tester);
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .push(MaterialPageRoute<void>(builder: (_) => screen)),
      );
      await letSettle(tester);
      return read;
    }

    testWidgets('the code pad still helps with the codes of today', (tester) async {
      final read = await late(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => askForCode(context), child: const Text('Open the pad')),
          ),
        ),
        DateTime(2027, 1, 15, 7),
      );
      read.read(chosenBatchProvider.notifier).choose(_next);
      await letSettle(tester, 1);
      await _tap(tester, find.text('Open the pad'));
      final booking = read.read(batchBookingsProvider(_next)).firstWhere((b) => !b.isCancelled);
      for (final letter in booking.code.split('-').last.split('').take(3)) {
        await tester.tap(find.bySemanticsLabel(letter).last);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await letSettle(tester, 1);
      expect(find.textContaining(booking.leadName), findsWidgets);
    });

    testWidgets('home is about the one that starts today, and the old one can be closed', (
      tester,
    ) async {
      final read = await late(
        tester,
        const Scaffold(body: LeaderTodayScreen()),
        DateTime(2027, 1, 15, 8),
      );
      expect(read.read(currentBatchProvider)!.id, _next);
      expect(find.text('Check people in'), findsWidgets);
      await _reach(tester, find.text('Still to close').hitTestable());
      await _tap(tester, find.textContaining('Over, and not closed yet.').hitTestable());
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      await letSettle(tester, 2);
      expect(read.read(batchByIdProvider(_out))!.status, BatchStatus.completed);
      expect(find.text('Still to close'), findsNothing);
      expect(read.read(currentBatchProvider)!.id, _next);
    });

    testWidgets('but whoever is missing on the old one still comes first', (tester) async {
      final read = await late(
        tester,
        const Scaffold(body: LeaderTodayScreen()),
        DateTime(2027, 1, 16, 8),
      );
      final people = [
        for (final entry in read.read(rosterProvider(_out)))
          if (entry.checkedIn) entry.participant.id,
      ];
      read.read(headcountsProvider.notifier).record(batchId: _out, here: {...people.skip(1)});
      await letSettle(tester);
      expect(read.read(currentBatchProvider)!.id, _out);
      expect(read.read(scannedBatchProvider)!.id, _next);
      expect(find.text('Open the count'), findsOneWidget);
      final row = find.byType(ComingBatch).hitTestable();
      await _reach(tester, find.textContaining('Began yesterday.'));
      expect(find.descendant(of: row, matching: find.textContaining('-')), findsNothing);
      expect(find.descendant(of: row, matching: find.text('days')), findsNothing);
    });

    testWidgets('a call from it is answered before anything of today', (tester) async {
      final read = await late(
        tester,
        const Scaffold(body: LeaderTodayScreen()),
        DateTime(2027, 1, 15, 8),
      );
      read.read(sessionProvider.notifier).signInAs('u-vikram');
      read.read(incidentsProvider.notifier).raise(kind: IncidentKind.sos);
      read.read(sessionProvider.notifier).signInAs(_stanzin);
      await letSettle(tester);
      expect(read.read(currentBatchProvider)!.id, _next);
      expect(find.text('Answer Vikram'), findsOneWidget);
    });
  });

  testWidgets('a phone number closes with the trek', (tester) async {
    final read = await pumpScreen(tester, const SizedBox(), as: 'u-vikram');
    final call = read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.altitude, batchId: _out, note: 'Dizzy.');
    final number = read.read(userByIdProvider('u-vikram'))!.phone;
    final session = read.read(sessionProvider.notifier)..signInAs(_stanzin);

    Future<bool> shown() async {
      final navigator = tester.state<NavigatorState>(find.byType(Navigator).first)
        ..popUntil((route) => route.isFirst);
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => IncidentScreen(incidentId: call.id)),
        ),
      );
      await letSettle(tester);
      for (var i = 0; i < 12; i++) {
        if (find.textContaining(number).evaluate().isNotEmpty) return true;
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -260));
        await tester.pump(const Duration(milliseconds: 400));
      }
      return false;
    }

    expect(await shown(), isTrue);
    read.read(batchesProvider.notifier).setStatus(_out, BatchStatus.completed);
    expect(await shown(), isTrue, reason: 'the call is still open');
    read.read(incidentsProvider.notifier).advance(call.id, IncidentStatus.resolved, 'Well again.');
    expect(await shown(), isFalse);
    session.signInAs('u-kabir');
    expect(await shown(), isTrue, reason: 'the safety desk may still ring them');
  });

  testWidgets('home says who an incident is about and what became of it', (tester) async {
    final read = await pumpScreen(
      tester,
      const LeaderTodayScreen(),
      as: _stanzin,
      now: _evening,
      tab: Routes.home,
    );
    final karthik = read
        .read(rosterProvider(_out))
        .firstWhere((entry) => entry.participant.name.startsWith('Karthik'));
    final call = read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.injury, batchId: _out, aboutIds: [karthik.participant.id]);
    await letSettle(tester);
    await _reach(tester, find.text('Karthik Raman, not answered yet, raised just now'));
    read.read(incidentsProvider.notifier).advance(call.id, IncidentStatus.acknowledged);
    await letSettle(tester);
    await _reach(tester, find.text('Karthik Raman, seen, raised just now'));
  });

  testWidgets('the tools in the pocket are the same for a leader as for a trekker', (tester) async {
    await pumpScreen(tester, const FieldScreen(), as: _stanzin, tab: Routes.field);
    expect(find.byType(ReachTiles), findsOneWidget);
    for (final (name, icon) in [
      ('Altitude check', Icons.monitor_heart_outlined),
      ('Lantern', Icons.flashlight_on_outlined),
      ('Compass', Icons.explore_outlined),
      ('Helplines', Icons.call_outlined),
    ]) {
      expect(find.text(name), findsOneWidget);
      expect(
        find.descendant(of: find.byType(ReachTiles), matching: find.byIcon(icon)),
        findsOneWidget,
      );
    }
    await _tap(tester, find.text('Lantern'));
    expect(pushed.last, Routes.lantern);
  });

  test('what a leader is told to do speaks to the leader', () {
    for (final score in const [
      LakeLouise(headache: 1, fatigue: 1, dizziness: 1),
      LakeLouise(headache: 2, stomach: 2, fatigue: 2, dizziness: 2),
      LakeLouise(headache: 3, stomach: 3, fatigue: 3, dizziness: 3),
      LakeLouise(fatigue: 2, stomach: 1),
    ]) {
      final words = score.adviceAbout('Harpreet');
      expect(words, contains('Harpreet'));
      expect(words, isNot(contains(RegExp(r'\b[Yy]ou\b|your|leader'))));
    }
  });
}

Future<void> _reach(WidgetTester tester, Finder what) async {
  await tester.scrollUntilVisible(
    what,
    160,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await letSettle(tester, 1);
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(what);
  await letSettle(tester, 1);
}
