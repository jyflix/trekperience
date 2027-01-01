import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/group_hill.dart';
import 'package:trekperience/features/leader/incident_screen.dart';
import 'package:trekperience/features/leader/leader_today_screen.dart';

import '../support/reading.dart';
import '../support/whole_app.dart';

const _stanzin = 'u-stanzin', _meera = 'u-meera', _kabir = 'u-kabir';

/// Out on the trail on the day of the tests, with seven people checked in.
const _out = 'ba-brahmatal-20270108';

/// From the moment somebody is missing until they are found.
void main() {
  setUpAll(loadFonts);

  List<RosterEntry> walkers(ProviderContainer read) => [
    for (final entry in read.read(rosterProvider(_out)))
      if (entry.checkedIn) entry,
  ];

  /// A count that misses [gone], and everybody's health checked just before.
  void count(ProviderContainer read, {Set<String> gone = const {}}) {
    final people = [for (final entry in walkers(read)) entry.participant];
    for (final person in people) {
      read
          .read(healthProvider.notifier)
          .add(
            batchId: _out,
            participantId: person.id,
            spo2: 91,
            pulse: 80,
            score: const LakeLouise(),
            altitudeM: 3000,
          );
    }
    read
        .read(headcountsProvider.notifier)
        .record(
          batchId: _out,
          here: {
            for (final person in people)
              if (!gone.contains(person.name.split(' ').first)) person.id,
          },
        );
  }

  /// The app as it is at [hour], in the world of the day of the tests.
  Future<(WholeApp, ProviderContainer)> start(WidgetTester tester, [DateTime? hour]) async {
    var now = testNow;
    final app = await WholeApp.start(tester, as: _stanzin, clock: () => now);
    final read = app.container..read(bookingsProvider);
    now = hour ?? now;
    read.invalidate(todayProvider);
    return (app, read);
  }

  Incident lost(ProviderContainer read) =>
      read.read(incidentsProvider).firstWhere((one) => one.kind == IncidentKind.lost);

  List<Notice> noticesAbout(ProviderContainer read, String id, {required String reader}) {
    read.read(sessionProvider.notifier).signInAs(reader);
    return [
      for (final notice in read.read(myNoticesProvider))
        if (notice.route == Routes.incident(id)) notice,
    ];
  }

  for (final (moment, hour) in [
    ('in the morning', DateTime(2027, 1, 10, 6, 20)),
    ('on the way', DateTime(2027, 1, 10, 11)),
    ('in camp', DateTime(2027, 1, 9, 18, 20)),
    ('on the last afternoon', DateTime(2027, 1, 12, 17)),
    ('the day after', DateTime(2027, 1, 13, 9)),
  ]) {
    testWidgets('home asks for whoever is missing before anything else, $moment', (tester) async {
      final (app, read) = await start(tester, hour);
      count(read, gone: {'Karthik'});
      await app.go(Routes.home, 3);
      expect(find.text('Find Karthik'), findsOneWidget);
      expect(find.textContaining('Not there when you counted at'), findsOneWidget);
      expect(find.text('Open the count'), findsOneWidget);
      expect(find.text('Raise an incident'), findsWidgets);
    });
  }

  testWidgets('home does not count them among those who are there', (tester) async {
    final read = await pumpScreen(
      tester,
      const LeaderTodayScreen(),
      as: _stanzin,
      now: DateTime(2027, 1, 9, 18, 20),
      tab: Routes.home,
    );
    count(read, gone: {'Karthik'});
    await letSettle(tester);
    expect(
      find.textContaining('6 of 11 are with you, Karthik is missing, 4 never checked in.'),
      findsOneWidget,
    );
    final hill = tester.widget<GroupHill>(find.byType(GroupHill).first);
    expect(hill.walkers, hasLength(6));
    expect(hill.label, contains('Karthik missing'));

    count(read);
    await letSettle(tester);
    expect(find.text('Find Karthik'), findsNothing);
    expect(find.textContaining('7 of 11 are with you'), findsOneWidget);
  });

  testWidgets('a count from before the app kept ids still says who was missing', (tester) async {
    final (_, read) = await start(tester);
    count(read, gone: {'Karthik'});
    expect(read.read(missingProvider(_out)).single.participant.name, 'Karthik Raman');
    // A count from an app that kept only the names.
    final old = read.read(batchHeadcountsProvider(_out)).first.toJson()..remove('missingIds');
    expect(Headcount.fromJson(old).missing, ['Karthik Raman']);
    expect(Headcount.fromJson(old).missingIds, isEmpty);
  });

  testWidgets('a trek that is over can still be closed, and says who was missing', (tester) async {
    final (app, read) = await start(tester, DateTime(2027, 1, 13, 9));
    count(read, gone: {'Karthik'});
    final karthik = read.read(missingProvider(_out)).single.participant;
    read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.lost, batchId: _out, aboutIds: [karthik.id]);
    await app.go(Routes.home, 3);
    await _tap(tester, find.text('Close the trek all the same'));
    expect(find.textContaining('Karthik Raman was missing at the last count'), findsOneWidget);
    await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
    await letSettle(tester, 2);
    expect(read.read(batchByIdProvider(_out))!.status, BatchStatus.completed);
  });

  testWidgets('finding them ends the call too, and everybody who heard it hears that', (
    tester,
  ) async {
    final (app, read) = await start(tester);
    count(read, gone: {'Karthik'});
    await app.go(Routes.home, 3);
    await _tap(tester, find.text('Raise an incident').first);
    expect(find.textContaining('Not at the headcount at 7:40 am.'), findsOneWidget);
    await _tap(tester, find.text('Raise it'));
    final call = lost(read);
    expect(call.aboutIds, [
      for (final entry in read.read(missingProvider(_out))) entry.participant.id,
    ]);

    // The count goes on where it was left.
    await app.go(Routes.headcount(_out), 2);
    expect(find.text('Karthik is missing'), findsOneWidget);
    expect(find.text('Open the call'), findsOneWidget);
    await _tap(tester, find.text('Found'));
    expect(find.text('Everyone is here'), findsOneWidget);
    expect(find.textContaining('The call about Karthik is still open'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    await _tap(tester, find.text('Close the call'));
    await _tap(tester, find.text('Close it'));
    expect(lost(read).status, IncidentStatus.resolved);
    expect(lost(read).events.last.text, 'Found, and back with the group.');
    expect(find.text('Done'), findsOneWidget);

    for (final reader in [_meera, _kabir]) {
      final heard = noticesAbout(read, call.id, reader: reader);
      expect(heard, hasLength(2), reason: reader);
      expect(heard.first.title, 'Closed: Lost or separated, Karthik Raman');
      expect(heard.first.body, 'Found, and back with the group.');
    }
  });

  testWidgets('a call about somebody else stays as it is', (tester) async {
    final (app, read) = await start(tester);
    count(read, gone: {'Karthik', 'Aditya'});
    final aditya = read.read(missingProvider(_out)).first.participant;
    read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.lost, batchId: _out, aboutIds: [aditya.id]);
    await app.go(Routes.headcount(_out), 2);
    await _tap(tester, find.text('Found').last);
    expect(find.text('Aditya is missing'), findsOneWidget);
    expect(find.textContaining('is still open'), findsNothing);
  });

  testWidgets('closing the call on its own page finds them in the count', (tester) async {
    final (app, read) = await start(tester);
    count(read, gone: {'Karthik', 'Aditya'});
    final karthik = read.read(missingProvider(_out)).last.participant;
    final call = read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.lost, batchId: _out, aboutIds: [karthik.id]);
    await app.go(Routes.headcount(_out), 2);
    app.router.push(Routes.incident(call.id)).ignore();
    await letSettle(tester, 2);
    await _tap(tester, find.text('I have seen it').hitTestable());
    await _tap(tester, find.text('Help is on the way').hitTestable());
    await _tap(tester, find.byType(SunButton).hitTestable().last);
    await _tap(tester, find.text('Close it').hitTestable());
    await _tap(tester, find.text('Found, and back with the group'));
    await _tap(tester, find.byType(SunButton).hitTestable().last);
    expect(read.read(missingProvider(_out)).single.participant.name, startsWith('Aditya'));
    app.router.pop();
    await letSettle(tester, 2);
    expect(find.text('Aditya is missing'), findsOneWidget);
  });

  testWidgets('their own number comes first, and nobody rings a friend who is here', (
    tester,
  ) async {
    final (app, read) = await start(tester);
    count(read, gone: {'Karthik'});
    await app.go(Routes.headcount(_out), 2);
    // Vikram booked for Karthik, who gave no number of his own.
    expect(
      find.textContaining('Vikram Iyer booked for them and is here. Ask Vikram.'),
      findsOneWidget,
    );
    expect(find.text('Call Vikram'), findsNothing);

    count(read, gone: {'Karthik', 'Vikram'});
    await letSettle(tester);
    expect(find.text('Karthik and Vikram are missing'), findsOneWidget);
    expect(
      find.textContaining(asWritten('at 3,000 m. Vikram Iyer booked for them.')),
      findsOneWidget,
    );
    expect(find.text('Call Vikram'), findsNWidgets(2));
  });

  group('closing an incident', () {
    testWidgets('takes a word about how it ended', (tester) async {
      final read = await pumpScreen(tester, const IncidentScreen(incidentId: 'in-sos'), as: _kabir);
      await _tap(tester, find.text('I have seen it'));
      await _tap(tester, find.text('Help is on the way'));
      // Help on the way needs none.
      expect(tester.widget<SunButton>(find.byType(SunButton).last).onPressed, isNotNull);
      await _tap(tester, find.byType(SunButton).last);
      await _tap(tester, find.text('Close it'));
      expect(tester.widget<SunButton>(find.byType(SunButton).last).onPressed, isNull);
      await _tap(tester, find.text('Safe, and not alone'));
      await _tap(tester, find.byType(SunButton).last);
      final closed = read.read(incidentsProvider).firstWhere((one) => one.id == 'in-sos');
      expect(closed.status, IncidentStatus.resolved);
      expect(closed.events.last.text, 'Safe, and not alone.');
    });

    testWidgets('calls a stone it went past skipped, not done', (tester) async {
      await pumpScreen(tester, const IncidentScreen(incidentId: 'in-sos'), as: _kabir);
      await tester.scrollUntilVisible(
        find.text('Closed'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Closed'));
      await letSettle(tester, 1);
      await _tap(tester, find.text('Closed'));
      await _tap(tester, find.text('Raised by mistake'));
      await _tap(tester, find.text('Close it').last);
      expect(find.bySemanticsLabel(RegExp('Help on the way, skipped')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Help on the way, done')), findsNothing);
    });
  });
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(what);
  await letSettle(tester, 1);
}
