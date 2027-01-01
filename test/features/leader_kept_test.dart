import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/briefing_note.dart';
import 'package:trekperience/features/leader/leader_batches.dart';
import 'package:trekperience/features/leader/reading_stone.dart';

import '../support/whole_app.dart';

const _stanzin = 'u-stanzin';

/// Out on the trail on the day of the tests, with seven people checked in.
const _out = 'ba-brahmatal-20270108';
final _evening = DateTime(2027, 1, 9, 17, 10);

/// What a leader has begun is still there when the phone closed the app, and
/// nobody who is missing holds up the rest of the trek for good.
void main() {
  setUpAll(loadFonts);

  late DateTime now;
  late JsonStore storage;
  setUp(() {
    now = _evening;
    storage = MemoryJsonStore();
  });

  /// Closes the app, if it is open, and opens it again on [path].
  Future<WholeApp> open(WidgetTester tester, String path, {bool isFirst = false}) async {
    await tester.pumpWidget(const SizedBox());
    final app = await WholeApp.start(
      tester,
      as: isFirst ? _stanzin : null,
      storage: storage,
      clock: () => now,
    );
    await app.go(path, 2);
    return app;
  }

  Future<void> see(WidgetTester tester, List<String> names) async {
    for (final name in names) {
      await _tap(tester, find.bySemanticsLabel(RegExp('^$name .*not seen yet')));
    }
  }

  Set<String> missing(ProviderContainer read) => {
    for (final entry in read.read(missingProvider(_out))) entry.participant.name.split(' ').first,
  };

  void count(ProviderContainer read, Set<String> gone) => read
      .read(headcountsProvider.notifier)
      .record(
        batchId: _out,
        here: {
          for (final entry in read.read(rosterProvider(_out)))
            if (!gone.contains(entry.participant.name.split(' ').first)) entry.participant.id,
        },
      );

  Incident callFor(ProviderContainer read, String first) => read
      .read(incidentsProvider.notifier)
      .raise(
        kind: IncidentKind.lost,
        batchId: _out,
        aboutIds: [
          for (final entry in read.read(rosterProvider(_out)))
            if (entry.participant.name.startsWith(first)) entry.participant.id,
        ],
      );

  group('a count that was broken off', () {
    testWidgets('goes on after the app was closed', (tester) async {
      await open(tester, Routes.headcount(_out), isFirst: true);
      await see(tester, ['Aditya', 'Harpreet', 'Karthik', 'Sourav']);
      expect(find.text('Finish with 3 missing'), findsOneWidget);

      now = now.add(const Duration(minutes: 5));
      final app = await open(tester, Routes.headcount(_out));
      expect(find.text('Finish with 3 missing'), findsOneWidget);
      expect(find.textContaining('last touched at 5:10 pm'), findsOneWidget);
      await _tap(tester, find.text('Finish with 3 missing'));
      expect(missing(app.container), hasLength(3));
    });

    testWidgets('can be started over, and is not taken up an hour later', (tester) async {
      await open(tester, Routes.headcount(_out), isFirst: true);
      await see(tester, ['Aditya', 'Harpreet']);
      var app = await open(tester, Routes.headcount(_out));
      await _tap(tester, find.text('Start over'));
      expect(find.text('Tap everyone you can see'), findsOneWidget);
      expect(find.text('Start over'), findsNothing);

      await see(tester, ['Aditya', 'Harpreet']);
      now = now.add(const Duration(hours: 1));
      app = await open(tester, Routes.headcount(_out));
      expect(find.text('Tap everyone you can see'), findsOneWidget);
      expect(missing(app.container), isEmpty);
    });

    testWidgets('gives way to a count that was noted since', (tester) async {
      final app = await open(tester, Routes.headcount(_out), isFirst: true);
      await see(tester, ['Aditya', 'Harpreet']);
      await app.go(Routes.home, 2);
      now = now.add(const Duration(minutes: 2));
      count(app.container, {'Karthik'});
      await app.go(Routes.headcount(_out), 2);
      expect(find.text('Karthik is missing'), findsOneWidget);
    });

    testWidgets('keeps the taps of a quick one too', (tester) async {
      await open(tester, Routes.headcount(_out), isFirst: true);
      await _tap(tester, find.text('Just count'));
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.bySemanticsLabel(RegExp('^Count one more')));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await open(tester, Routes.headcount(_out));
      expect(find.bySemanticsLabel(RegExp('^Count one more. 3 of 7')), findsOneWidget);
    });
  });

  testWidgets('a check that was begun is still there after the app was closed', (tester) async {
    await open(tester, Routes.health(_out), isFirst: true);
    final stones = find.byType(ReadingStone).hitTestable();
    await tester.tap(stones.first);
    await tester.tap(stones.last);
    await letSettle(tester, 1);
    expect(find.text('Ask the four questions'), findsOneWidget);
    await open(tester, Routes.health(_out));
    expect(find.text('Ask the four questions'), findsOneWidget);
  });

  testWidgets('so are the words of a briefing', (tester) async {
    Future<void> reach() => tester.scrollUntilVisible(
      find.byType(TextField),
      160,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await open(tester, Routes.briefing(_out), isFirst: true);
    await reach();
    await tester.enterText(find.byType(TextField), 'Hot poha first.');
    await letSettle(tester, 1);
    await open(tester, Routes.briefing(_out));
    await reach();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Hot poha first.');
  });

  testWidgets('a round with everybody in it does not wait for two hours', (tester) async {
    now = DateTime(2027, 1, 9, 21);
    final app = await open(tester, Routes.home, isFirst: true);
    for (final entry in app.container.read(groupProvider(_out))) {
      app.container
          .read(healthProvider.notifier)
          .add(
            batchId: _out,
            participantId: entry.participant.id,
            spo2: 91,
            pulse: 80,
            score: const LakeLouise(),
            altitudeM: 3030,
          );
    }
    await app.go(Routes.health(_out), 2);
    expect(find.text('All 7 are checked'), findsOneWidget);
    now = DateTime(2027, 1, 10, 4, 30);
    await tester.pump(const Duration(seconds: 31));
    await letSettle(tester, 1);
    expect(find.text('Morning round'), findsWidgets);
    expect(find.text('Set oxygen and pulse'), findsOneWidget);
  });

  group('somebody who is missing', () {
    testWidgets('gets a call of their own, whoever else was called for', (tester) async {
      final app = await open(tester, Routes.home, isFirst: true);
      final read = app.container;
      count(read, {'Harpreet'});
      callFor(read, 'Harpreet');
      count(read, {'Karthik'});
      await letSettle(tester);
      expect(find.text('Raise an incident'), findsWidgets);
      await app.go(Routes.headcount(_out), 2);
      expect(find.text('Open the call'), findsNothing);
      await _tap(tester, find.text('Raise an incident'));
      await _tap(tester, find.text('Raise it'));
      expect(read.read(incidentsProvider).first.aboutNames, ['Karthik Raman']);
      expect(read.read(incidentsProvider).first.note, contains('on Sat, 9 Jan'));
    });

    testWidgets('and has left the trek is taken off on the roster', (tester) async {
      final app = await open(tester, Routes.home, isFirst: true);
      count(app.container, {'Karthik'});
      await app.go(Routes.headcount(_out), 2);
      await tester.scrollUntilVisible(
        find.text('Somebody has left the trek'),
        160,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await _tap(tester, find.text('Somebody has left the trek'));
      expect(app.at, Routes.roster);
      await _tap(tester, find.bySemanticsLabel(RegExp('^Karthik Raman is here. Undo')));
      expect(missing(app.container), isEmpty);
      await app.go(Routes.home, 2);
      expect(find.text('Find Karthik'), findsNothing);
      expect(find.textContaining('6 of 11 are with you, 5 not checked in.'), findsOneWidget);
    });

    testWidgets('does not keep the trek open once their call is closed', (tester) async {
      final app = await open(tester, Routes.home, isFirst: true);
      final read = app.container;
      count(read, {'Karthik'});
      final call = callFor(read, 'Karthik');
      read
          .read(incidentsProvider.notifier)
          .advance(call.id, IncidentStatus.resolved, 'With the police now.');
      now = DateTime(2027, 1, 13, 9);
      read.invalidate(todayProvider);
      await letSettle(tester);
      expect(find.text('Find Karthik'), findsOneWidget);
      expect(find.text('Close the trek all the same'), findsOneWidget);
    });
  });

  test('a briefing keeps its hours when the batch moves to other days', () {
    final note = RoomMessage(
      id: 'rm-1',
      batchId: _out,
      authorId: _stanzin,
      text: 'Kal subah.',
      at: DateTime(2027, 1, 1),
      pinned: true,
      briefing: Briefing(
        day: 1,
        start: DateTime(2027, 1, 8, 6, 30),
        turnBy: DateTime(2027, 1, 8, 13),
      ),
    );
    final told = briefingIn(note, date: DateTime(2027, 1, 20))!;
    expect(told.start, DateTime(2027, 1, 20, 6, 30));
    expect(told.turnBy, DateTime(2027, 1, 20, 13));
  });
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(what);
  await letSettle(tester, 1);
}
