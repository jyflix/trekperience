import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/gear_data.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/briefing_note.dart';
import 'package:trekperience/features/leader/briefing_plan.dart';
import 'package:trekperience/features/leader/briefing_screen.dart';
import 'package:trekperience/features/leader/incident_parts.dart';
import 'package:trekperience/features/leader/incident_screen.dart';
import 'package:trekperience/features/leader/incident_words.dart';
import 'package:trekperience/features/leader/leader_incidents_screen.dart';
import 'package:trekperience/features/leader/start_dial.dart';
import 'package:trekperience/features/leader/trail_day.dart';

import '../support/app.dart';

const _stanzin = 'u-stanzin', _kabir = 'u-kabir', _yash = 'u-yash', _meera = 'u-meera';

/// The evening of day 2, when tomorrow gets briefed.
final _evening = DateTime(2027, 1, 9, 17, 10);

void main() {
  setUpAll(loadFonts);

  Incident incident(ProviderContainer read, String id) =>
      read.read(incidentsProvider).firstWhere((one) => one.id == id);

  Future<void> reach(WidgetTester tester, Finder what) async {
    await tester.scrollUntilVisible(what, 160, scrollable: find.byType(Scrollable).first);
    // Clear of the button at the bottom.
    await Scrollable.ensureVisible(tester.element(what), alignment: .5);
    await letSettle(tester, 1);
  }

  group('incident', () {
    testWidgets('moves through all four stones, and the person who called sees it', (tester) async {
      final read = await pumpScreen(tester, const IncidentScreen(incidentId: 'in-sos'), as: _kabir);
      expect(find.text('Help is on the way'), findsNothing);

      // Seen takes one tap.
      await tester.tap(find.text('I have seen it'));
      await letSettle(tester);
      expect(incident(read, 'in-sos').status, IncidentStatus.acknowledged);

      // Help asks what to tell them.
      await tester.tap(find.text('Help is on the way'));
      await letSettle(tester);
      await tester.tap(find.text('Two of us are on the way'));
      await tester.pump();
      await tester.tap(find.text('Help is on the way').last);
      await letSettle(tester);
      expect(incident(read, 'in-sos').status, IncidentStatus.responding);
      expect(incident(read, 'in-sos').events.last.text, 'Two of us are on the way.');

      await tester.tap(find.text('Close it'));
      await letSettle(tester);
      await tester.enterText(find.byType(TextField), 'Found at the stream.');
      await tester.tap(find.text('Safe, and not alone'));
      await tester.pump();
      await tester.tap(find.text('Close it').last);
      await letSettle(tester);
      expect(incident(read, 'in-sos').status, IncidentStatus.resolved);
      expect(
        incident(read, 'in-sos').events.last.text,
        'Safe, and not alone. Found at the stream.',
      );
      expect(find.text('Close it'), findsNothing);

      // The same page, for the one who called.
      read.read(sessionProvider.notifier).signInAs(_yash);
      await letSettle(tester);
      await reach(tester, find.text('Safe, and not alone. Found at the stream.'));
      expect(find.text('I am safe'), findsNothing);
      expect(
        read.read(noticesProvider).where((notice) => notice.route == Routes.incident('in-sos')),
        isNotEmpty,
      );
    });

    testWidgets('a stone further on can be tapped to skip ahead', (tester) async {
      final read = await pumpScreen(tester, const IncidentScreen(incidentId: 'in-sos'), as: _kabir);
      await reach(tester, find.text('Closed'));
      await tester.tap(find.text('Closed'));
      await letSettle(tester);
      await tester.tap(find.text('Raised by mistake'));
      await tester.pump();
      await tester.tap(find.text('Close it'));
      await letSettle(tester);
      expect(incident(read, 'in-sos').status, IncidentStatus.resolved);
    });

    testWidgets('the person who called has no controls, but can say they are safe', (tester) async {
      final read = await pumpScreen(tester, const IncidentScreen(incidentId: 'in-sos'), as: _yash);
      expect(find.text('I have seen it'), findsNothing);
      expect(find.text('Call 112'), findsOneWidget);
      await reach(tester, find.text('I am safe'));
      await tester.tap(find.text('I am safe'));
      await letSettle(tester);
      await tester.tap(find.text('Yes, I am safe'));
      await letSettle(tester);
      expect(incident(read, 'in-sos').isOpen, isFalse);
      expect(find.text('Call 112'), findsNothing);
    });

    testWidgets('notes go into the log of everyone', (tester) async {
      final read = await pumpScreen(
        tester,
        const IncidentScreen(incidentId: 'in-batch'),
        as: _meera,
      );
      expect(find.text('Help is on the way'), findsNothing);
      await reach(tester, find.text('Add a note'));
      await tester.tap(find.text('Add a note'));
      await letSettle(tester);
      await tester.tap(find.text('Add the note'));
      await letSettle(tester);
      expect(incident(read, 'in-batch').events, hasLength(3), reason: 'nothing written yet');
      await tester.enterText(find.byType(TextField), 'A jeep is waiting at Lohajung.');
      await tester.pump();
      await tester.tap(find.text('Add the note'));
      await letSettle(tester);
      expect(incident(read, 'in-batch').events.last.text, 'A jeep is waiting at Lohajung.');
      expect(incident(read, 'in-batch').status, IncidentStatus.acknowledged);
    });

    testWidgets('shows who it is about to the leader, with what a doctor asks', (tester) async {
      await pumpScreen(tester, const IncidentScreen(incidentId: 'in-batch'), as: _stanzin);
      expect(find.textContaining('Harpreet Gill, '), findsOneWidget);
      await reach(tester, find.textContaining('blood group AB+'));
    });

    testWidgets('is closed to people it does not concern', (tester) async {
      await pumpScreen(tester, const IncidentScreen(incidentId: 'in-batch'), as: 'u-ananya');
      expect(find.text('Not for this account'), findsOneWidget);
      expect(find.textContaining('Harpreet'), findsNothing);
    });

    testWidgets('a drill says so first, and a missing position is called missing', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _kabir);
      read.read(flagsProvider.notifier).set(const AppFlags(sosDrill: true));
      final drill = read.read(incidentsProvider.notifier).raise(kind: IncidentKind.lost);
      await pumpPage(tester, IncidentScreen(incidentId: drill.id));
      expect(find.textContaining('This is a drill'), findsOneWidget);
      await reach(tester, find.textContaining('This is an exercise'));
      await reach(tester, find.textContaining('The phone had no position'));
      expect(find.text('Open in maps'), findsNothing);
      // Nobody should ring the real 112 for practice.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await letSettle(tester);
      expect(find.text('Call 112'), findsNothing);
      expect(handOver(drill, null, null), startsWith('DRILL.'));
      expect(handOver(drill, null, null), contains('Position not known'));
    });

    testWidgets('knows who it is about even when two people share a name', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _stanzin);
      final batch = read.read(onTrailBatchProvider)!;
      final roster = read.read(rosterProvider(batch.id));
      final call = incident(read, 'in-batch');
      final harpreet = aboutOn(call, roster).single;
      final twin = RosterEntry(
        participant: harpreet.participant.copyWith(id: 'p-twin'),
        booking: harpreet.booking,
      );
      expect(aboutOn(call, [...roster, twin]), [harpreet]);
      // One from before the app kept it goes by the note.
      final old = Incident.fromJson(call.toJson()..remove('aboutIds'));
      expect(aboutOn(old, roster), [harpreet]);
    });

    testWidgets('names only people it can be sure of', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _stanzin);
      final batch = read.read(onTrailBatchProvider)!;
      final roster = read.read(rosterProvider(batch.id));
      final call = incident(read, 'in-batch');
      List<String> about(String note) => [
        for (final entry in namedIn(call.copyWith(note: note), roster)) entry.participant.name,
      ];
      expect(about('Harpreet has a headache.'), ['Harpreet Gill']);
      expect(about('Harpreetam has a headache.'), isEmpty);
      expect(about('Somebody has a headache.'), isEmpty);
      // Two people with one first name: only the full name will do.
      final twin = RosterEntry(
        participant: Participant(id: 'twin', name: 'Harpreet Kaur', age: 30, phone: ''),
        booking: roster.first.booking,
      );
      expect(namedIn(call.copyWith(note: 'Harpreet fell.'), [...roster, twin]), isEmpty);
      expect(
        namedIn(call.copyWith(note: 'Harpreet Kaur fell.'), [
          ...roster,
          twin,
        ]).single.participant.id,
        'twin',
      );
    });
  });

  group('incidents tab', () {
    testWidgets('opens what is open and keeps what is over', (tester) async {
      await pumpScreen(tester, const LeaderIncidentsScreen(), as: _stanzin, tab: Routes.incidents);
      expect(find.text('1 open incident'), findsOneWidget);
      await tester.tap(find.text('Harpreet Gill'));
      await letSettle(tester);
      expect(pushed, [Routes.incident('in-batch')]);
    });

    testWidgets('raises one that lands on the safety desk and opens it', (tester) async {
      final read = await pumpScreen(
        tester,
        const LeaderIncidentsScreen(),
        as: _stanzin,
        tab: Routes.incidents,
      );
      await reach(tester, find.text('Raise an incident'));
      await tester.tap(find.text('Raise an incident'));
      await letSettle(tester);
      await tester.tap(find.text('Injury'));
      await tester.pump();
      final who = find.widgetWithText(PickChip, 'Harpreet Gill');
      await tester.ensureVisible(who);
      await tester.pump();
      await tester.tap(who);
      await tester.ensureVisible(find.text('Raise it'));
      await tester.pump();
      await tester.tap(find.text('Raise it'));
      await letSettle(tester);
      final raised = read.read(incidentsProvider).first;
      expect(raised.kind, IncidentKind.injury);
      expect(raised.batchId, read.read(onTrailBatchProvider)!.id);
      expect(raised.aboutIds, incident(read, 'in-batch').aboutIds);
      expect(pushed.last, Routes.incident(raised.id));
    });

    testWidgets('somebody else\'s call on the batch is answered from the list', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _stanzin);
      final batch = read.read(onTrailBatchProvider)!;
      final walker = read
          .read(batchBookingsProvider(batch.id))
          .firstWhere((booking) => !booking.isCancelled)
          .userId;
      read.read(sessionProvider.notifier).signInAs(walker);
      final call = read.read(incidentsProvider.notifier).raise(kind: IncidentKind.sos);
      read.read(sessionProvider.notifier).signInAs(_stanzin);
      await pumpPage(tester, const LeaderIncidentsScreen());
      expect(find.text('2 open incidents'), findsOneWidget);
      await tester.tap(find.text('I have seen it'));
      await letSettle(tester);
      expect(incident(read, call.id).status, IncidentStatus.acknowledged);
      expect(find.text('I have seen it'), findsNothing);
    });

    testWidgets('without a batch there is the SOS', (tester) async {
      await pumpScreen(tester, const LeaderIncidentsScreen(), as: 'u-pema', tab: Routes.incidents);
      expect(find.text('All quiet'), findsOneWidget);
      expect(find.text('Raise an incident'), findsNothing);
      await reach(tester, find.text('Open the SOS'));
      await tester.tap(find.text('Open the SOS'));
      await letSettle(tester);
      expect(pushed, [Routes.sos]);
    });
  });

  group('briefing', () {
    Future<(ProviderContainer, Batch)> open(WidgetTester tester, {DateTime? now}) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _stanzin, now: now ?? _evening);
      final batch = read.read(onTrailBatchProvider)!;
      await pumpPage(tester, BriefingScreen(batchId: batch.id));
      return (read, batch);
    }

    testWidgets('ends as the pinned note in the room, and members are told', (tester) async {
      final (read, batch) = await open(tester);
      await tester.tap(find.bySemanticsLabel('15 minutes earlier'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('15 minutes earlier'));
      await letSettle(tester);
      expect(find.text('6:30 am'), findsOneWidget);
      await tester.tap(find.text('Pin it in the room'));
      await letSettle(tester, 3);

      final note = read.read(roomProvider(batch.id)).last;
      expect(note.pinned, isTrue);
      expect(note.text, startsWith('Day 3, Sunday 10 January'));
      expect(note.text, contains('We walk at 6:30 am.'));
      final booker = read.read(batchBookingsProvider(batch.id)).first.userId;
      expect(
        read
            .read(noticesProvider)
            .where((notice) => notice.userId == booker && notice.route == Routes.room(batch.id)),
        isNotEmpty,
      );

      await tester.tap(find.text('Open the room'));
      await letSettle(tester);
      expect(pushed, [Routes.room(batch.id)]);
    });

    testWidgets('a new version takes the old one down', (tester) async {
      final (read, batch) = await open(tester);
      final before = read.read(roomProvider(batch.id)).where((message) => message.pinned).length;
      await tester.tap(find.text('Pin it in the room'));
      await letSettle(tester, 3);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 1500));
      await letSettle(tester);
      await tester.tap(find.bySemanticsLabel('15 minutes later'));
      await letSettle(tester);
      await tester.tap(find.text('Pin the new version'));
      await letSettle(tester, 3);
      final pinned = read.read(roomProvider(batch.id)).where((message) => message.pinned);
      expect(pinned, hasLength(before + 1));
      expect(pinned.where((message) => BriefingNote.isOne(message.text)), hasLength(1));
      expect(pinned.last.text, contains('We walk at 7:15 am.'));
    });

    testWidgets('the wheel turns under a finger and clicks into a quarter', (tester) async {
      var said = 0;
      await pumpScreen(
        tester,
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => StartDial(
              label: 'We walk at',
              minutes: 420,
              onChanged: (minutes) => said = minutes,
              sunrise: 7.1,
              sunset: 17.5,
            ),
          ),
        ),
      );
      final wheel = tester.getCenter(find.text('We walk at')).translate(0, 130);
      final finger = await tester.startGesture(wheel);
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await finger.up();
      await letSettle(tester);
      expect(said, lessThan(420 - 60));
      expect(said % 15, 0);
    });

    testWidgets('can be set with a screen reader', (tester) async {
      await open(tester);
      final time = tester.getSemantics(find.bySemanticsLabel('We walk at'));
      expect(time.value, '7:00 am');
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.decrease,
          nodeId: time.id,
          viewId: tester.view.viewId,
        ),
      );
      await letSettle(tester);
      expect(find.text('6:45 am'), findsOneWidget);
    });

    testWidgets('own wording keeps up with the wheel', (tester) async {
      final (read, batch) = await open(tester);
      await reach(tester, find.text('Change the wording'));
      await tester.tap(find.text('Change the wording'));
      await letSettle(tester);
      await tester.enterText(
        find.byType(TextField),
        'Day 3. Slow and steady. We walk at 7:00 am. Hot poha first.',
      );
      await tester.pump();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 2500));
      await letSettle(tester);
      await tester.tap(find.bySemanticsLabel('15 minutes earlier'));
      await letSettle(tester);
      await tester.tap(find.text('Pin it in the room'));
      await letSettle(tester, 3);
      expect(
        read.read(roomProvider(batch.id)).last.text,
        'Day 3. Slow and steady. We walk at 6:45 am. Hot poha first.',
      );
    });

    testWidgets('is closed once the trek is over, and for strangers', (tester) async {
      final (read, batch) = await open(tester);
      final past = read
          .read(myBatchesProvider)
          .firstWhere((batch) => batch.status == BatchStatus.completed);
      await pumpPage(tester, BriefingScreen(batchId: past.id));
      expect(find.text('This trek is over'), findsOneWidget);
      await pumpPage(tester, BriefingScreen(batchId: batch.id));
      read.read(sessionProvider.notifier).signInAs('u-bikram');
      await letSettle(tester);
      expect(find.text('Someone else briefs this batch'), findsOneWidget);
    });
  });

  group('the plan of a day', () {
    late Batch batch;
    late List<Trek> treks;

    Future<void> load(WidgetTester tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _stanzin);
      batch = read.read(onTrailBatchProvider)!;
      treks = read.read(liveTreksProvider);
    }

    testWidgets('holds for every day of every trek', (tester) async {
      await load(tester);
      final date = DateTime(2027, 1, 20);
      for (final trek in treks) {
        for (var number = 1; number <= trek.itinerary.length; number++) {
          final day = TrailDay.of(trek, number)!;
          final plan = BriefingPlan.usual(day, date, batch);
          final why = '${trek.name}, day $number';
          expect(plan.start.isSameDay(date) || number == 1, isTrue, reason: why);
          expect(plan.turnBy == null, day.goal == null, reason: why);
          if (number > 1) {
            expect(plan.turnBy?.isAfter(plan.start) ?? true, isTrue, reason: why);
          }
          final note = BriefingNote(
            day: day,
            date: date,
            start: plan.start,
            turnBy: plan.turnBy,
            carry: [for (final one in daypackFor(trek, 1, gearCatalog)) one.name],
          ).write();
          final told = BriefingNote.read(note, date: date);
          expect(told?.day, number, reason: why);
          expect(told?.turnBy?.hour, plan.turnBy?.hour, reason: why);
        }
      }
    });

    testWidgets('is for tomorrow, for today before they set off, and never past the end', (
      tester,
    ) async {
      await load(tester);
      final trek = treks.firstWhere((trek) => trek.id == batch.trekId);
      List<int> days(DateTime now, {bool hasSetOff = true}) => [
        for (final one in daysToBrief(trek, batch, now, hasSetOff: hasSetOff)) one.day.number,
      ];
      expect(days(batch.start.plusDays(-6)), [1]);
      expect(days(batch.start.plusDays(1)), [3]);
      expect(days(batch.start.plusDays(1), hasSetOff: false), [2, 3]);
      expect(days(batch.end), isEmpty);
      expect(days(batch.end.plusDays(3)), isEmpty);
    });

    testWidgets('warns of the dark at both ends', (tester) async {
      await load(tester);
      final trek = treks.firstWhere((trek) => trek.id == batch.trekId);
      final day = TrailDay.of(trek, 3)!, date = DateTime(2027, 1, 10);
      BriefingPlan from(int hour, [int? turn]) => BriefingPlan(
        day: day,
        date: date,
        start: DateTime(2027, 1, 10, hour),
        turnBy: turn == null ? null : DateTime(2027, 1, 10, turn),
      );
      expect(from(8).cautions, isEmpty);
      expect(from(4).cautions.single.text, contains('headlamp'));
      expect(from(15).cautions.any((caution) => caution.isGrave), isTrue);
      expect(from(8, 9).cautions.single.text, contains('after you turn round'));
      expect(from(8, 17).cautions.single.isGrave, isTrue);
    });
  });

  group('every screen builds', () {
    for (final (name, dark, size, scale) in [
      ('in the dark', true, const Size(390, 844), 1.0),
      ('small with large text', false, const Size(320, 640), 1.6),
    ]) {
      testWidgets(name, (tester) async {
        for (final as in [_stanzin, _meera, _kabir, _yash]) {
          final read = await pumpScreen(
            tester,
            const LeaderIncidentsScreen(),
            as: as,
            now: _evening,
            dark: dark,
            size: size,
            textScale: scale,
            still: scale > 1,
          );
          final batch = read
              .read(batchesProvider)
              .firstWhere((batch) => batch.status == BatchStatus.onTrail);
          for (final page in [
            const IncidentScreen(incidentId: 'in-sos'),
            const IncidentScreen(incidentId: 'in-batch'),
            const IncidentScreen(incidentId: 'gone'),
            BriefingScreen(batchId: batch.id),
            const BriefingScreen(batchId: 'gone'),
          ]) {
            await pumpPage(tester, page);
            for (var i = 0; i < 6; i++) {
              await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
              await tester.pump(const Duration(milliseconds: 500));
            }
            expect(tester.takeException(), isNull, reason: '$page as $as');
          }
        }
      });
    }
  });
}

/// Opens [page] on top of whatever is showing, as the router would.
Future<void> pumpPage(WidgetTester tester, Widget page) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  navigator.popUntil((route) => route.isFirst);
  navigator.push(MaterialPageRoute<void>(builder: (_) => page)).ignore();
  await letSettle(tester);
}
