import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/data/weather/weather.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/field_screen.dart';
import 'package:trekperience/features/leader/headcount_screen.dart';
import 'package:trekperience/features/leader/health_round_screen.dart';
import 'package:trekperience/features/leader/health_rounds.dart';
import 'package:trekperience/features/leader/leader_batches.dart';
import 'package:trekperience/features/leader/leader_today_screen.dart';
import 'package:trekperience/features/leader/person_sheet.dart';
import 'package:trekperience/features/leader/reading_stone.dart';
import 'package:trekperience/features/leader/roster_screen.dart';
import 'package:trekperience/features/leader/scan_desk.dart';
import 'package:trekperience/features/leader/scan_screen.dart';
import 'package:trekperience/features/leader/today_parts.dart';

import '../support/whole_app.dart';

const _stanzin = 'u-stanzin';

/// Out on the trail on the day of the tests, with seven people checked in.
const _out = 'ba-brahmatal-20270108';
const _group = ['Aditya', 'Debjani', 'Harpreet', 'Karthik', 'Lakshmi', 'Sourav', 'Vikram'];
final _evening = DateTime(2027, 1, 9, 18, 10);
final _fair = WeatherDay(
  date: DateTime(2027, 1, 9),
  kind: WeatherKind.clear,
  minC: -4,
  maxC: 6,
  rainPct: 10,
  windKmh: 8,
  uv: 5,
  sunrise: DateTime(2027, 1, 9, 7, 2),
  sunset: DateTime(2027, 1, 9, 17, 31),
);

void main() {
  setUpAll(loadFonts);

  group('the scanner', () {
    Future<ProviderContainer> desk(WidgetTester tester) =>
        pumpScreen(tester, const SizedBox(), as: _stanzin);

    Booking away(ProviderContainer read) => read
        .read(bookingsProvider)
        .firstWhere((b) => b.batchId == _out && !b.isCancelled && b.checkedInIds.isEmpty);

    String passOf(ProviderContainer read, Booking booking) =>
        BoardingPass.of(booking, read.read(batchByIdProvider(booking.batchId))!).encode();

    testWidgets('checks a whole party in once, and then says so', (tester) async {
      final read = await desk(tester), booking = away(read), pass = passOf(read, booking);
      expect(read.read(scanDeskProvider).read(pass).kind, ScanKind.here);
      expect(
        read.read(bookingByIdProvider(booking.id))!.checkedInIds,
        unorderedEquals([for (final person in booking.people) person.id]),
      );
      expect(read.read(scanDeskProvider).read(pass).kind, ScanKind.alreadyHere);
    });

    testWidgets('takes the typed code for the same pass', (tester) async {
      final read = await desk(tester), booking = away(read);
      expect(read.read(scanDeskProvider).type(booking.code).kind, ScanKind.here);
      expect(read.read(scanDeskProvider).type('TRK-ZZZZZ').kind, ScanKind.unknown);
    });

    testWidgets('turns away what is not for today, and checks nobody in', (tester) async {
      final read = await desk(tester), booking = away(read), pass = passOf(read, booking);
      final other = read
          .read(bookingsProvider)
          .firstWhere((b) => b.batchId != _out && !b.isCancelled);
      final before = read.read(bookingsProvider);
      final scanner = read.read(scanDeskProvider);
      expect(scanner.read(passOf(read, other)).kind, ScanKind.otherBatch);
      expect(scanner.read('${pass}x').kind, ScanKind.damaged);
      expect(scanner.read('upi://pay?pa=someone').kind, ScanKind.notAPass);
      expect(read.read(bookingsProvider), same(before));
    });

    testWidgets('knows a cancelled booking', (tester) async {
      var now = testNow;
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => now);
      final read = app.container;
      final next = read.read(nextBatchProvider)!;
      final booking = read
          .read(bookingsProvider)
          .firstWhere((b) => b.batchId == next.id && !b.isCancelled);
      final pass = passOf(read, booking);
      read.read(sessionProvider.notifier).signInAs(booking.userId);
      read.read(bookingsProvider.notifier).cancel(booking.id);

      // The day it starts, with the batch before it brought home.
      read.read(sessionProvider.notifier).signInAs(_stanzin);
      now = next.reportsAt;
      read.read(batchesProvider.notifier).setStatus(_out, BatchStatus.completed);
      read.invalidate(todayProvider);
      expect(read.read(currentBatchProvider)?.id, next.id);
      expect(read.read(scanDeskProvider).read(pass).kind, ScanKind.cancelled);
    });

    testWidgets('a tick set by a pass can be taken back', (tester) async {
      final read = await pumpScreen(tester, const ScanScreen(), as: _stanzin);
      final booking = away(read);
      await _tap(tester, find.textContaining('Type'));
      for (final letter in booking.code.split('-').last.split('')) {
        await tester.tap(find.bySemanticsLabel(letter));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await letSettle(tester);
      if (read.read(bookingByIdProvider(booking.id))!.checkedInIds.isEmpty) {
        await _tap(tester, find.byType(SunButton).last);
      }
      final first = booking.people.first;
      expect(read.read(bookingByIdProvider(booking.id))!.checkedInIds, contains(first.id));
      await _tap(tester, find.bySemanticsLabel('${first.name} is here'));
      expect(read.read(bookingByIdProvider(booking.id))!.checkedInIds, isNot(contains(first.id)));
    });
  });

  group('a health round', () {
    HealthReading reading(String who, DateTime at, {int spo2 = 92, LakeLouise? score}) =>
        HealthReading(
          id: '$who $at',
          batchId: 'b',
          participantId: who,
          participantName: who,
          spo2: spo2,
          pulse: 80,
          score: score,
          altitudeM: 3000,
          at: at,
          byId: 'l',
        );
    final people = [
      for (final name in ['a', 'b', 'c']) Participant(id: name, name: name, age: 30),
    ];

    test('starts with whoever was flagged last time and keeps that order', () {
      final last = [reading('c', DateTime(2027, 1, 8, 18), spo2: 75)];
      final fresh = HealthRound.at(_evening, group: people, readings: last);
      expect([for (final one in fresh.people) one.person.id], ['c', 'a', 'b']);
      final later = HealthRound.at(
        _evening,
        group: people,
        readings: [reading('a', _evening, spo2: 70), ...last],
      );
      expect([for (final one in later.people) one.person.id], ['c', 'a', 'b']);
      expect(later.done, 1);
      expect({for (final one in later.toWatch) one.person.id}, {'a', 'c'});
    });

    test('a check past midnight belongs to the evening before', () {
      final round = HealthRound.at(
        DateTime(2027, 1, 10, 1),
        group: people,
        readings: [reading('a', DateTime(2027, 1, 9, 19))],
      );
      expect(round.isEvening, isTrue);
      expect(round.done, 1);
    });

    test('gives altitude sickness its name only when the score counts', () {
      final unwell = reading('a', _evening, score: const LakeLouise(headache: 2, fatigue: 1));
      expect(flagsOf(unwell).single, contains('altitude sickness'));
      expect(flagsOf(unwell, scoreCounts: false).single, isNot(contains('altitude sickness')));
      expect(flagsOf(reading('a', _evening)), isEmpty);
    });

    testWidgets('saves what was set by finger and goes on to the next', (tester) async {
      final read = await pumpScreen(
        tester,
        const HealthRoundScreen(batchId: _out),
        as: _stanzin,
        now: _evening,
      );
      // Yesterday's patient comes first.
      expect(find.text('Harpreet Gill'), findsOneWidget);
      await _measure(tester);
      await _answer(tester, const ['No to all four']);
      final before = read.read(batchHealthProvider(_out)).length;
      await _tap(tester, find.text('Save Harpreet'));
      final saved = read.read(batchHealthProvider(_out));
      expect(saved.length, before + 1);
      expect(saved.first.participantName, 'Harpreet Gill');
      expect(saved.first.score, const LakeLouise());
      expect(saved.first.altitudeM, greaterThan(2500));
      expect(find.text('Aditya Mohanty'), findsOneWidget);
      expect(find.text('1 of 7 done'), findsOneWidget);
    });

    testWidgets('two stones pushed in the same moment both count', (tester) async {
      await pumpScreen(
        tester,
        const HealthRoundScreen(batchId: _out),
        as: _stanzin,
        now: _evening,
      );
      final stones = find.byType(ReadingStone).hitTestable();
      await tester.tap(stones.first);
      await tester.tap(stones.last);
      await letSettle(tester, 1);
      expect(find.text('Ask the four questions'), findsOneWidget);
    });

    testWidgets('stays with somebody it flags, and says what to do', (tester) async {
      final read = await pumpScreen(
        tester,
        const HealthRoundScreen(batchId: _out),
        as: _stanzin,
        now: _evening,
      );
      await _measure(tester);
      await _answer(tester, const ['No to all four', 'Headache, severe']);
      expect(find.text('Look at Harpreet again'), findsOneWidget);
      await _tap(tester, find.text('Save Harpreet'));
      expect(read.read(batchHealthProvider(_out)).first.needsAttention, isTrue);
      expect(find.text('Look at Harpreet again'), findsOneWidget);
      // To the leader, not to Harpreet.
      expect(find.textContaining('Do not take Harpreet higher'), findsOneWidget);
      expect(find.textContaining('Tell your leader'), findsNothing);
      expect(find.text('On to Aditya'), findsOneWidget);
      await _tap(tester, find.text('Raise an incident'));
      expect(find.textContaining('Oxygen '), findsWidgets);
      await _tap(tester, find.text('Raise it'));
      final raised = read.read(incidentsProvider).first;
      expect(raised.batchId, _out);
      expect(pushed.last, Routes.incident(raised.id));
    });

    testWidgets('keeps a half-done check while the leader is away', (tester) async {
      final app = await WholeApp.start(tester, as: _stanzin, clock: () => _evening);
      await app.go(Routes.health(_out), 2);
      await _measure(tester);
      expect(find.text('Ask the four questions'), findsOneWidget);
      await app.go(Routes.field);
      await app.go(Routes.health(_out), 2);
      expect(find.text('Ask the four questions'), findsOneWidget);
    });

    testWidgets('opens at the person somebody asked for, ready to measure', (tester) async {
      final app = await WholeApp.start(tester, as: _stanzin);
      final kartik = app.container
          .read(groupProvider(_out))
          .firstWhere((entry) => entry.participant.name.startsWith('Karthik'));
      await app.go('${Routes.health(_out)}?person=${kartik.participant.id}', 2);
      expect(find.text('Karthik Raman'), findsOneWidget);
      expect(find.text('Set oxygen and pulse'), findsOneWidget);
    });

    testWidgets('ends with the group side by side and whom to watch', (tester) async {
      await pumpScreen(tester, const HealthRoundScreen(batchId: _out), as: _stanzin);
      expect(find.text('Watch Harpreet'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Oxygen in the group')), findsOneWidget);
    });
  });

  group('a headcount', () {
    Future<ProviderContainer> count(WidgetTester tester) =>
        pumpScreen(tester, const HeadcountScreen(batchId: _out), as: _stanzin);

    Future<void> see(WidgetTester tester, Iterable<String> names) async {
      for (final name in names) {
        await _tap(tester, find.bySemanticsLabel(RegExp('^$name .*not seen yet')));
      }
    }

    testWidgets('one missing is noted and leads to an incident', (tester) async {
      final read = await count(tester);
      await see(tester, _group.take(6));
      await _tap(tester, find.text('Finish with 1 missing'));
      expect(find.text('Vikram is missing'), findsOneWidget);
      final noted = read.read(batchHeadcountsProvider(_out)).first;
      expect(noted.missing, ['Vikram Iyer']);
      expect(noted.at, testNow);

      await _tap(tester, find.text('Raise an incident'));
      await _tap(tester, find.text('Raise it'));
      final raised = read.read(incidentsProvider).first;
      expect(raised.kind, IncidentKind.lost);
      expect(raised.batchId, _out);
      expect(raised.events.first.text, contains('Vikram'));
      expect(pushed.last, Routes.incident(raised.id));
    });

    testWidgets('somebody found closes the ring and is noted too', (tester) async {
      final read = await count(tester);
      await see(tester, _group.take(6));
      await _tap(tester, find.text('Finish with 1 missing'));
      await _tap(tester, find.text('Found'));
      expect(find.text('Everyone is here'), findsOneWidget);
      expect(read.read(batchHeadcountsProvider(_out)).first.everyoneHere, isTrue);
    });

    testWidgets('works the same without motion and with large letters', (tester) async {
      final read = await pumpScreen(
        tester,
        const HeadcountScreen(batchId: _out),
        as: _stanzin,
        size: const Size(320, 640),
        textScale: 1.6,
        still: true,
      );
      await see(tester, _group.take(5));
      await _tap(tester, find.text('Finish with 2 missing'));
      expect(find.text('Sourav and Vikram are missing'), findsOneWidget);
      await _tap(tester, find.text('Found').first);
      expect(find.text('Vikram is missing'), findsOneWidget);
      await _tap(tester, find.text('Found'));
      expect(find.text('Everyone is here'), findsOneWidget);
      expect(read.read(batchHeadcountsProvider(_out)).first.everyoneHere, isTrue);
    });

    testWidgets('a wrong tap can be taken back before it is noted', (tester) async {
      await count(tester);
      await see(tester, _group);
      expect(find.text('All 7 are here'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel(RegExp('^Aditya .*, seen')));
      expect(find.text('Finish with 1 missing'), findsOneWidget);
    });

    testWidgets('a screen reader counts on, and says how many', (tester) async {
      final semantics = tester.ensureSemantics();
      await count(tester);
      await _tap(tester, find.text('Just count'));
      for (var i = 0; i < 3; i++) {
        final more = find.semantics.byPredicate(
          (node) =>
              node.label.startsWith('Count one more') &&
              node.getSemanticsData().hasAction(SemanticsAction.tap),
        );
        expect([for (final node in more.evaluate()) node.label], ['Count one more. $i of 7']);
        tester.semantics.tap(more);
        await letSettle(tester, 1);
      }
      semantics.dispose();
    });

    testWidgets('by taps the number has to match', (tester) async {
      final read = await count(tester);
      await _tap(tester, find.text('Just count'));
      final more = find.bySemanticsLabel(RegExp('^Count one more'));
      for (var i = 0; i < 8; i++) {
        await tester.tap(more);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await letSettle(tester, 1);
      expect(find.text('All 7 are here'), findsNothing);
      final before = read.read(batchHeadcountsProvider(_out)).length;
      await _tap(tester, find.text('Take one back'));
      await _tap(tester, find.text('All 7 are here'));
      expect(read.read(batchHeadcountsProvider(_out)).length, before + 1);
      expect(read.read(batchHeadcountsProvider(_out)).first.everyoneHere, isTrue);
    });
  });

  group('a leader who is paused while out', () {
    Future<void> see(WidgetTester tester, Widget page, String tab) async {
      final read = await pumpScreen(tester, page, as: DemoAccounts.admin, tab: tab);
      read.read(usersProvider.notifier).setSuspended(_stanzin, true, reason: 'A trial');
      read.read(sessionProvider.notifier)
        ..signOut()
        ..signInAs(_stanzin);
      await letSettle(tester);
    }

    for (final (name, page, tab) in const [
      ('home', LeaderTodayScreen(), Routes.home),
      ('the roster', RosterScreen(), Routes.roster),
      ('the field tab', FieldScreen(), Routes.field),
    ]) {
      testWidgets('reads on $name who to call, and not that nobody is there', (tester) async {
        await see(tester, page, tab);
        expect(find.text('Your account is paused'), findsOneWidget);
        expect(find.text('Your group still needs you'), findsOneWidget);
        expect(find.textContaining('Organiser, '), findsOneWidget);
        expect(find.textContaining(RegExp('Nobody|are here|not checked in|Scan')), findsNothing);
      });
    }

    testWidgets('can still raise an incident', (tester) async {
      await see(tester, const FieldScreen(), Routes.field);
      expect(find.text('Raise an incident'), findsOneWidget);
    });
  });

  group('who may see what', () {
    testWidgets("another leader's people stay closed", (tester) async {
      for (final screen in const [
        HealthRoundScreen(batchId: _out),
        HeadcountScreen(batchId: _out),
      ]) {
        final read = await pumpScreen(tester, screen, as: 'u-sayali');
        expect(read.read(rosterProvider(_out)), isEmpty);
        expect(find.text('Someone else leads this batch'), findsOneWidget);
        for (final name in _group) {
          expect(find.textContaining(name), findsNothing);
        }
      }
    });

    testWidgets('health closes again once the batch is over', (tester) async {
      final read = await pumpScreen(tester, const RosterScreen(), as: _stanzin, tab: Routes.roster);
      await _tap(tester, find.text('Harpreet Gill'));
      expect(find.text('Blood group'), findsOneWidget);
      await tester.tapAt(const Offset(200, 20));
      await letSettle(tester, 1);

      final over = read.read(batchesProvider).firstWhere((b) => b.leaderId == _stanzin && b.isOver);
      expect(closedBecause(over), isNotNull);
      read.read(chosenBatchProvider.notifier).choose(over.id);
      await letSettle(tester, 1);
      final person = read.read(rosterProvider(over.id)).first.participant;
      await _tap(tester, find.text(person.name).first);
      expect(find.text('Blood group'), findsNothing);
      expect(find.text(closedBecause(over)!), findsWidgets);
    });

    testWidgets('a tool opened by a link still has a way out', (tester) async {
      final app = await WholeApp.start(tester, as: _stanzin);
      for (final tool in [Routes.scan, Routes.health(_out), Routes.headcount(_out)]) {
        await app.go(tool, 2);
        await _tap(tester, find.byIcon(Icons.arrow_back_rounded).hitTestable().last);
        await letSettle(tester);
        expect(find.byType(FieldScreen).hitTestable(), findsOneWidget, reason: tool);
      }
    });

    testWidgets('a batch that has not begun has nobody to count', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _stanzin);
      final next = read.read(nextBatchProvider)!;
      await pumpScreen(tester, HeadcountScreen(batchId: next.id), as: _stanzin);
      expect(find.textContaining('Not before'), findsOneWidget);
    });
  });

  group('the field tab', () {
    testWidgets('shows how far each tool is and opens it', (tester) async {
      await pumpScreen(tester, const FieldScreen(), as: _stanzin, tab: Routes.field);
      expect(find.text('7 of 11 are here'), findsOneWidget);
      expect(find.text('All 7 in, 14 h ago'), findsOneWidget);
      expect(find.text('See Harpreet first'), findsOneWidget);
      await _tap(tester, find.text('Headcount'));
      expect(pushed.last, Routes.headcount(_out));
    });

    testWidgets('a count made now is on it', (tester) async {
      final read = await pumpScreen(tester, const FieldScreen(), as: _stanzin, tab: Routes.field);
      final here = {for (final e in read.read(groupProvider(_out))) e.participant.id};
      read.read(headcountsProvider.notifier).record(batchId: _out, here: here.skip(1).toSet());
      await letSettle(tester, 1);
      expect(find.text('Aditya missing at 7:40 am'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Headcount.*, due now')), findsOneWidget);
    });

    testWidgets('fair weather is not called good to go where avalanches come down', (tester) async {
      for (final (id, words) in [
        ('brahmatal', 'Fair weather'),
        ('rajmachi', 'Weather: good to go'),
      ]) {
        await pumpScreen(
          tester,
          Material(
            child: WeatherLine(catalogTreks.firstWhere((trek) => trek.id == id), now: testNow),
          ),
          as: _stanzin,
          overrides: [
            weatherProvider(id).overrideWith(
              (ref) async => WeatherReport(
                now: _fair.at(testNow),
                days: [_fair],
                source: WeatherSource.live,
                fetchedAt: testNow,
              ),
            ),
          ],
        );
        expect(find.text(words), findsOneWidget);
        expect(
          find.textContaining('There is avalanche danger.'),
          id == 'brahmatal' ? findsOneWidget : findsNothing,
        );
      }
    });

    testWidgets('protocols open without anything else', (tester) async {
      await pumpScreen(tester, const FieldScreen(), as: 'u-bikram', tab: Routes.field);
      await _tap(tester, find.text('Lightning'));
      expect(find.textContaining('At the first thunder, get off ridges'), findsOneWidget);
    });
  });

  group('every screen holds together', () {
    final screens = <String, Widget>{
      'today': const LeaderTodayScreen(),
      'roster': const RosterScreen(),
      'scan': const ScanScreen(),
      'field': const FieldScreen(),
      'health': const HealthRoundScreen(batchId: _out),
      'count': const HeadcountScreen(batchId: _out),
      'a batch that is gone': const HeadcountScreen(batchId: 'gone'),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets(name, (tester) async {
        // Out with a batch, between two, and with none at all.
        for (final who in [_stanzin, 'u-sayali', 'u-bikram']) {
          for (final now in [testNow, _evening]) {
            await pumpScreen(tester, screen, as: who, now: now, dark: true);
            await pumpScreen(
              tester,
              screen,
              as: who,
              now: now,
              size: const Size(320, 640),
              textScale: 1.6,
              still: true,
            );
          }
        }
      });
    }
  });

  testWidgets('through the day one tool after the other is due', (tester) async {
    var now = testNow;
    final app = await WholeApp.start(tester, as: _stanzin, clock: () => now);
    final read = app.container;
    final group = [for (final entry in read.read(groupProvider(_out))) entry.participant];
    await app.go(Routes.field, 2);

    Future<String?> dueAt(DateTime time) async {
      now = time;
      // The page looks at the clock twice a minute.
      await tester.pump(const Duration(seconds: 31));
      await letSettle(tester, 1);
      final due = find.bySemanticsLabel(RegExp(', due now'));
      return due.evaluate().isEmpty ? null : tester.getSemantics(due.first).label.split(',').first;
    }

    void count() => read
        .read(headcountsProvider.notifier)
        .record(batchId: _out, here: {for (final person in group) person.id});

    // Somebody is flagged: they come before everything else.
    expect(await dueAt(testNow), 'Morning round');
    final harpreet = group.firstWhere((person) => person.name.startsWith('Harpreet'));
    read
        .read(healthProvider.notifier)
        .add(
          batchId: _out,
          participantId: harpreet.id,
          spo2: 90,
          pulse: 80,
          score: const LakeLouise(),
          altitudeM: 2800,
        );
    expect(await dueAt(testNow), 'Headcount');
    count();
    expect(await dueAt(testNow.add(const Duration(minutes: 5))), isNull);
    expect(await dueAt(DateTime(2027, 1, 9, 15)), 'Headcount');
    count();
    expect(await dueAt(DateTime(2027, 1, 9, 15, 5)), 'Briefing');
    expect(await dueAt(DateTime(2027, 1, 9, 16, 30)), 'Evening round');
  });
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(what);
  await letSettle(tester, 1);
}

/// Pushes both stones a little, as a finger would.
Future<void> _measure(WidgetTester tester) async {
  final stones = find.byType(ReadingStone).hitTestable();
  await tester.drag(stones.first, const Offset(0, -30));
  await tester.drag(stones.last, const Offset(0, 30));
  await letSettle(tester, 1);
}

Future<void> _answer(WidgetTester tester, List<String> labels) async {
  for (final label in labels) {
    await _tap(tester, find.bySemanticsLabel(label));
  }
}
