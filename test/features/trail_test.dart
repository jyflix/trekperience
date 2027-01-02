import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/data/catalog/safety_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/seed/people.dart' show isSampleNumber;
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/altitude_check_screen.dart';
import 'package:trekperience/features/trail/before_walk.dart';
import 'package:trekperience/features/trail/compass_maths.dart';
import 'package:trekperience/features/trail/compass_screen.dart';
import 'package:trekperience/features/trail/compass_sensor.dart';
import 'package:trekperience/features/trail/distress_signal.dart';
import 'package:trekperience/features/trail/keep_recording.dart';
import 'package:trekperience/features/trail/lantern_screen.dart';
import 'package:trekperience/features/trail/recap_screen.dart';
import 'package:trekperience/features/trail/recap_story.dart';
import 'package:trekperience/features/trail/signal_view.dart';
import 'package:trekperience/features/trail/sos_button.dart';
import 'package:trekperience/features/trail/sos_contacts.dart';
import 'package:trekperience/features/trail/sos_raised.dart';
import 'package:trekperience/features/trail/sos_screen.dart';
import 'package:trekperience/features/trail/sos_words.dart';
import 'package:trekperience/features/trail/symptom_check.dart';
import 'package:trekperience/features/trail/trail_plan.dart';
import 'package:trekperience/features/trail/trail_screen.dart';

import '../support/app.dart';
import '../support/whole_app.dart' show accountOf;

const _member = 'u-ananya', _leader = 'u-stanzin';

Future<void> _tap(WidgetTester tester, Finder what, [int seconds = 2]) async {
  await tester.ensureVisible(what);
  await tester.pump();
  await tester.tap(what);
  await letSettle(tester, seconds);
}

/// Keeps a finger on the red button for [seconds].
Future<void> _hold(WidgetTester tester, double seconds) async {
  final finger = await tester.startGesture(tester.getCenter(find.byType(HoldToConfirm)));
  for (var t = 0.0; t < seconds; t += .1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await finger.up();
  await letSettle(tester);
}

/// Somebody who is out with Stanzin's batch today.
String _walker(ProviderContainer app) {
  app.read(sessionProvider.notifier).signInAs(_leader);
  final batch = app.read(onTrailBatchProvider)!;
  return app
      .read(bookingsProvider)
      .firstWhere((b) => b.batchId == batch.id && !b.isCancelled && b.userId != 'u-yash')
      .userId;
}

/// What the torch was told, oldest first.
List<bool> _torch({bool works = true}) {
  final told = <bool>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    Phone.channel,
    (call) async {
      if (call.method != 'torch') return null;
      final on = switch (call.arguments) {
        final bool on => on,
        final Map<Object?, Object?> map => map.values.contains(true),
        _ => false,
      };
      told.add(on);
      return works;
    },
  );
  return told;
}

/// A phone that says what the test makes it say.
class _Gps implements PositionSource {
  _Gps({this.trouble});

  GpsTrouble? trouble;
  Fix? now;

  /// Location is switched off, and whoever looks hears nothing and that it ended.
  bool isSilent = false;
  final said = StreamController<Fix>.broadcast(sync: true);

  @override
  Future<GpsTrouble?> prepare({bool toRecord = false}) async => trouble;

  @override
  Stream<Fix> watch({required String title, required String text}) => said.stream;

  @override
  Stream<Fix> look() => isSilent ? const Stream.empty() : said.stream;

  @override
  Future<Fix?> current({bool ask = false}) async => now;

  @override
  Future<void> openSettings(GpsTrouble trouble) async {}
}

Fix _fix(Duration age, {double lat = 30.1, double accuracy = 12, double? altitude}) =>
    Fix(lat: lat, lng: 79.2, accuracyM: accuracy, at: testNow.subtract(age), altitudeM: altitude);

void main() {
  setUpAll(loadFonts);

  group('a walk', () {
    testWidgets('played on the sofa ends in the journal and in its recap', (tester) async {
      final app = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail);
      app.read(chosenTrekProvider.notifier).choose('harihar-fort');
      await letSettle(tester, 1);
      final before = app.read(myLogsProvider).length;
      final stamps = app.read(passportProvider).stamps.length;

      await _tap(tester, find.text('Walk it here'), 1);
      expect(app.read(myLiveTrekProvider).simulated, isTrue);
      expect(find.text('Simulated'), findsWidgets);
      app.read(liveTrekProvider.notifier).setPace(4);
      for (var i = 0; i < 60 && find.text('Plant the flag').evaluate().isEmpty; i++) {
        await letSettle(tester, 1);
      }
      await _tap(tester, find.text('Plant the flag'), 5);

      final logs = app.read(myLogsProvider);
      expect(logs, hasLength(before + 1));
      final log = logs.firstWhere((log) => log.simulated && log.trekId == 'harihar-fort');
      expect(log.finished, isTrue);
      expect(log.trace, isNotEmpty);
      expect(app.read(passportProvider).stamps, hasLength(stamps), reason: 'a sofa is no summit');
      expect(pushed.last, Routes.recap(log.id));
      expect(app.read(myLiveTrekProvider).isOn, isFalse);
    });

    testWidgets('that turned back is kept as that', (tester) async {
      final app = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail);
      await app.read(liveTrekProvider.notifier).start('kedarkantha', simulated: true);
      await letSettle(tester, 12);
      await _tap(tester, find.text('Pause'));
      await _tap(tester, find.text('Hold to finish'));
      expect(find.text('Turn back here'), findsNothing, reason: 'a tap is not a hold');
      final finger = await tester.startGesture(tester.getCenter(find.text('Keep holding')));
      await letSettle(tester);
      await finger.up();
      await letSettle(tester, 1);
      await _tap(tester, find.text('Turn back here'), 5);
      final log = app.read(myLogsProvider).firstWhere((log) => log.simulated && !log.finished);
      expect(log.trekId, 'kedarkantha');
      expect(pushed.last, Routes.recap(log.id));
    });

    testWidgets('without leave to use the GPS says what to do instead', (tester) async {
      final app = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail);
      app.read(chosenTrekProvider.notifier).choose('kalsubai');
      await letSettle(tester, 1);
      await _tap(tester, find.text('Track with GPS'));
      expect(app.read(myLiveTrekProvider).isOn, isFalse);
      expect(app.read(liveTrekProvider).trouble, GpsTrouble.denied);
      expect(find.text('Try again'), findsOneWidget);
      await _tap(tester, find.text('Walk it here instead'));
      expect(app.read(myLiveTrekProvider).simulated, isTrue);
      app.read(liveTrekProvider.notifier).discard();
      await letSettle(tester, 1);
    });

    testWidgets('on the day itself offers to tell somebody at home', (tester) async {
      final app = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail);
      expect(find.text('Tell someone at home'), findsNothing, reason: 'the trek is days away');
      app.read(chosenTrekProvider.notifier).choose('kalsubai');
      await letSettle(tester, 1);
      expect(find.text('Tell someone at home'), findsOneWidget);
      await _tap(tester, find.text('Night sky'));
      expect(pushed.last, Routes.sky('kalsubai'));
    });

    testWidgets('on a restricted trek is asked about first', (tester) async {
      final gps = _Gps();
      final app = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail, gps: gps);
      app.read(chosenTrekProvider.notifier).choose('triund');
      await letSettle(tester, 1);
      expect(tester.widget<WayToWalk>(find.byType(WayToWalk).first).title, 'Walk it here');
      for (final answer in ['Not now', 'I asked, I may go']) {
        await _tap(tester, find.text('Track with GPS'));
        expect(app.read(myLiveTrekProvider).isOn, isFalse);
        final note = app.read(trekByIdProvider('triund'))!.accessNote;
        expect(note, contains('prohibited'));
        expect(find.textContaining('prohibited').hitTestable(), findsOneWidget);
        await _tap(tester, find.text(answer));
      }
      expect(app.read(myLiveTrekProvider).isOn, isTrue);
      app.read(liveTrekProvider.notifier).discard();
      await letSettle(tester, 1);
    });

    testWidgets('says what ends a recording, until they have recorded one', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final asked = <String>[];
      final app = await pumpScreen(tester, const TrailScreen(), as: 'u-sneha', tab: Routes.trail);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, (call) async {
        asked.add(call.method);
        return null;
      });
      app.read(chosenTrekProvider.notifier).choose('kalsubai');
      await letSettle(tester, 1);
      expect(app.read(hasRecordedProvider), isFalse);
      expect(find.textContaining('clearing it stops the recording'), findsOneWidget);
      await _tap(tester, find.text('Battery settings'), 1);
      expect(asked, contains('batterySettings'));
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('SOS', () {
    testWidgets('held twice is still one call, and help answers on the page', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final walker = _walker(app);
      final shown = await pumpScreen(tester, const SosScreen(), as: walker);
      final before = shown.read(incidentsProvider).length;

      await _hold(tester, 1.5);
      expect(shown.read(incidentsProvider), hasLength(before), reason: 'let go too early');
      await _hold(tester, 3.3);
      expect(shown.read(incidentsProvider), hasLength(before + 1));
      final call = shown.read(mySosProvider)!;
      // The same call again, from another way in.
      final again = shown.read(incidentsProvider.notifier).raise(kind: IncidentKind.sos);
      expect(again.id, call.id);
      expect(shown.read(incidentsProvider), hasLength(before + 1));

      shown.read(sessionProvider.notifier).signInAs(_leader);
      shown
          .read(incidentsProvider.notifier)
          .advance(call.id, IncidentStatus.acknowledged, 'I see you. Stay where you are.');
      shown.read(sessionProvider.notifier).signInAs(walker);
      await letSettle(tester);
      expect(find.textContaining('I see you. Stay where you are.'), findsWidgets);

      await _tap(tester, find.text('I am safe'), 1);
      await _tap(tester, find.text('Yes, I am safe'));
      expect(shown.read(mySosProvider), isNull);
      expect(
        shown.read(incidentsProvider).firstWhere((one) => one.id == call.id).status,
        IncidentStatus.resolved,
      );
    });

    testWidgets('works for a guest', (tester) async {
      final app = await pumpScreen(tester, const SosScreen(), as: null);
      await _hold(tester, 3.3);
      expect(app.read(mySosProvider), isNotNull);
    });

    /// The page on a phone that [gps] is the eye of.
    Future<ProviderContainer> open(WidgetTester tester, _Gps gps, {String? as = _member}) =>
        pumpScreen(tester, const SosScreen(), as: as, gps: gps);

    testWidgets('never sends an old position as a new one', (tester) async {
      final gps = _Gps();
      final app = await open(tester, gps);
      gps.said.add(_fix(const Duration(days: 3), lat: 28.5));
      await letSettle(tester, 1);
      expect(find.textContaining('3 days ago'), findsOneWidget);
      await _hold(tester, 3.3);
      var call = app.read(mySosProvider)!;
      expect(call.hasPosition, isFalse);
      expect(call.note, contains('was last at 28.50000, 79.20000, at 7:40 am on Wed, 6 Jan'));
      expect(call.note, isNot(contains('ago')), reason: 'it is read later');
      await letSettle(tester);
      expect(find.text('The phone was last at'), findsOneWidget);

      // The sky opens while the page is up.
      gps.said.add(_fix(Duration.zero, altitude: 3105));
      await letSettle(tester, 1);
      call = app.read(mySosProvider)!;
      expect((call.lat, call.positionAt, call.positionWithinM), (30.1, testNow, 12));
      expect(call.altitudeM, 3105);
      expect(find.text('The phone was last at'), findsNothing);
      expect(find.textContaining('Within 12 m, just now, at 7:40 am'), findsOneWidget);
    });

    testWidgets('a walk paused hours ago does not stand in for where they are', (tester) async {
      final gps = _Gps();
      final app = await open(tester, gps);
      app.read(chosenTrekProvider.notifier).choose('kalsubai');
      await app.read(liveTrekProvider.notifier).start('kalsubai');
      // Good to six metres, and from two hours ago.
      gps.said.add(_fix(const Duration(hours: 2), lat: 19.6, accuracy: 6));
      app.read(liveTrekProvider.notifier).pause();
      gps.said.add(_fix(const Duration(minutes: 1), accuracy: 40));
      await letSettle(tester, 1);
      await _hold(tester, 3.3);
      expect(app.read(mySosProvider)!.lat, 30.1);
      app.read(liveTrekProvider.notifier).discard();
      await letSettle(tester, 1);
    });

    testWidgets('a rough position is used, and called rough', (tester) async {
      final gps = _Gps(trouble: GpsTrouble.rough)..now = _fix(Duration.zero, accuracy: 2000);
      final app = await open(tester, gps);
      await _hold(tester, 3.3);
      await _tap(tester, find.text('Find my position'));
      expect(app.read(mySosProvider)!.positionWithinM, 2000);
      expect(find.textContaining('only a rough position'), findsOneWidget);
      expect(find.text('Open settings'), findsOneWidget);
    });

    testWidgets('says first what to do and that nobody has been told', (tester) async {
      await open(tester, _Gps());
      await _hold(tester, 3.3);
      await letSettle(tester);
      expect(find.text('Now call 112'), findsOneWidget);
      final truth = find.text('The app has told nobody outside this phone.');
      expect(truth.hitTestable(), findsOneWidget, reason: 'without scrolling');
      expect(
        tester.getTopLeft(truth).dy,
        lessThan(tester.getTopLeft(find.byType(MessageContact)).dy),
      );
    });

    testWidgets('never says that help is coming, whatever is answered', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final walker = _walker(app);
      final shown = await pumpScreen(tester, const SosScreen(), as: walker);
      await _hold(tester, 3.3);
      final call = shown.read(mySosProvider)!;
      shown.read(sessionProvider.notifier).signInAs(_leader);
      shown.read(incidentsProvider.notifier).advance(call.id, IncidentStatus.responding);
      shown.read(sessionProvider.notifier).signInAs(walker);
      await letSettle(tester);
      expect(find.text('Have you called 112?'), findsOneWidget);
      expect(find.text('Nobody is on the way because of this app.'), findsOneWidget);
      expect(find.textContaining('elp is on the way'), findsNothing);
      expect(shown.read(myNoticesProvider).first.body, contains('part of the demo'));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: shown,
          child: MaterialApp(
            theme: TrailTheme.day,
            home: const Scaffold(body: OpenSosLine()),
          ),
        ),
      );
      await letSettle(tester);
      expect(find.textContaining('It is part of the demo. Call 112'), findsOneWidget);
    });

    testWidgets('a call that nobody saw is not called seen once it is closed', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, _Gps());
      await _hold(tester, 3.3);
      await _tap(tester, find.text('I am safe'), 1);
      await _tap(tester, find.text('Yes, I am safe'));
      await tester.ensureVisible(find.text('Closed'));
      await letSettle(tester, 1);
      expect(find.byType(SosRaised), findsOneWidget);
      for (final (step, state) in [
        ('Noted', 'done'),
        ('Seen', 'skipped'),
        ('Answered', 'skipped'),
        ('Closed', 'done'),
      ]) {
        expect(find.bySemanticsLabel(RegExp('^$step, $state')), findsOneWidget, reason: step);
      }
      semantics.dispose();
    });

    test('a message that is sent says how old its position is', () {
      String message(Whereabouts at) =>
          sosMessage(at: at, now: testNow, isDrill: false, feet: false, name: 'Ananya');
      const live = LiveTrek();
      final old = _fix(const Duration(days: 3), altitude: 220);
      final at = Whereabouts.of(live: live, now: testNow, fix: old);
      expect((at.fix, at.lastFix, at.heightM), (null, old, null));
      expect(message(at), contains('does not know where I am now'));
      expect(message(at), contains('3 days ago, at 7:40 am on Wed, 6 Jan'));
      final fresh = Whereabouts.of(
        live: live,
        now: testNow,
        fix: _fix(const Duration(minutes: 12), altitude: 3100),
      );
      expect(fresh.heightM, 3100);
      expect(message(fresh), contains('Within 12 m, 12 min ago, at 7:28 am'));
    });

    testWidgets('still knows where the call came from after a restart', (tester) async {
      final gps = _Gps();
      final app = await open(tester, gps);
      app
          .read(incidentsProvider.notifier)
          .raise(
            kind: IncidentKind.sos,
            lat: 30.1,
            lng: 79.2,
            positionAt: testNow.subtract(const Duration(minutes: 10)),
            positionWithinM: 12,
            altitudeM: 3105,
          );
      // The page opens anew, and the phone has not found itself yet.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: MaterialApp(theme: TrailTheme.day, home: const SosScreen()),
        ),
      );
      await letSettle(tester);
      expect(find.byType(SosRaised), findsOneWidget);
      expect(find.text('30.10000, 79.20000'), findsOneWidget);
      expect(find.textContaining('Within 12 m, 10 min ago'), findsOneWidget);
    });

    testWidgets('does not say that nothing was found once it was', (tester) async {
      final gps = _Gps(trouble: GpsTrouble.off);
      await open(tester, gps);
      await _hold(tester, 3.3);
      await _tap(tester, find.text('Find my position'));
      expect(find.text('Location is switched off on this phone.'), findsOneWidget);
      gps.said.add(_fix(Duration.zero));
      await letSettle(tester, 1);
      expect(find.text('Location is switched off on this phone.'), findsNothing);
      expect(find.text('Open settings'), findsNothing);
      expect(find.text('Find it again'), findsOneWidget);
    });

    testWidgets('looks again by itself when location is switched on later', (tester) async {
      final gps = _Gps()..isSilent = true;
      await open(tester, gps);
      expect(find.textContaining('This phone has no position yet'), findsOneWidget);
      gps.isSilent = false;
      await letSettle(tester, 21);
      gps.said.add(_fix(Duration.zero));
      await letSettle(tester, 1);
      expect(find.textContaining('Your position goes with it'), findsOneWidget);
    });

    testWidgets('a call about somebody else stays where it was raised', (tester) async {
      final gps = _Gps();
      final app = await pumpScreen(tester, const SizedBox(), as: _leader, gps: gps);
      final batch = app.read(onTrailBatchProvider)!;
      final hurt = app
          .read(batchBookingsProvider(batch.id))
          .expand((booking) => booking.people)
          .firstWhere((person) => person.name != 'Stanzin Dorje');
      final call = app
          .read(incidentsProvider.notifier)
          .raise(
            kind: IncidentKind.sos,
            lat: 30.1,
            lng: 79.2,
            positionAt: testNow.subtract(const Duration(minutes: 20)),
            positionWithinM: 12,
            aboutIds: [hurt.id],
          );
      expect(call.isAboutOthers, isTrue);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: MaterialApp(theme: TrailTheme.day, home: const SosScreen()),
        ),
      );
      await letSettle(tester);
      // The leader has gone down to where there is a network.
      gps.said.add(_fix(Duration.zero, lat: 30.2));
      await letSettle(tester, 1);
      expect(app.read(mySosProvider)!.lat, 30.1);
      expect(find.text('30.10000, 79.20000'), findsOneWidget);
      gps.now = _fix(Duration.zero, lat: 30.1003);
      await _tap(tester, find.text('Find it again'));
      expect(app.read(mySosProvider)!.lat, 30.1003, reason: 'they asked for it');
    });

    testWidgets('a real call stays one when drills are switched on, and a drill a drill', (
      tester,
    ) async {
      final app = await open(tester, _Gps());
      await _hold(tester, 3.3);
      app.read(flagsProvider.notifier).state = const AppFlags(sosDrill: true);
      await letSettle(tester, 1);
      expect(find.text('Now call 112'), findsOneWidget);
      expect(find.text('Call 112'), findsOneWidget);
      expect(find.text('Call 112, only if it is real'), findsNothing);
    });

    testWidgets('a contact the demo made up does not swallow the message', (tester) async {
      final app = await open(tester, _Gps());
      final contact = app.read(currentUserProvider)!.emergency!;
      expect(isSampleNumber(contact.phone), isTrue);
      await _hold(tester, 3.3);
      expect(find.text('Message somebody'), findsOneWidget);
      expect(find.textContaining('${contact.name} is a sample person'), findsOneWidget);
      expect(find.bySemanticsLabel('Call ${contact.name}'), findsNothing);
    });

    test('a walk that was paused and forgotten is no place to look for them', () {
      final trek = catalogTreks.firstWhere((trek) => trek.id == 'brahmatal');
      LiveTrek walk(LivePhase phase, int days) => LiveTrek(
        phase: phase,
        trekId: trek.id,
        startedAt: testNow.subtract(Duration(days: days)),
      );
      expect(Whereabouts.isOut(walk(LivePhase.paused, 1), trek, testNow), isTrue);
      expect(Whereabouts.isOut(walk(LivePhase.paused, trek.days), trek, testNow), isFalse);
      expect(Whereabouts.isOut(walk(LivePhase.running, trek.days), trek, testNow), isTrue);
    });
  });

  group('the altitude check', () {
    testWidgets('sends every red flag straight down, with no score', (tester) async {
      final signs = [...Safety.brain.signs, ...Safety.lungs.signs];
      expect(signs, hasLength(10));
      for (final sign in signs) {
        final app = await pumpScreen(tester, const AltitudeCheckScreen());
        await _tap(tester, find.text(sign));
        expect(find.text('Go down now'), findsOneWidget, reason: sign);
        expect(find.textContaining('of 12'), findsNothing);
        expect(app.read(symptomChecksProvider), isEmpty);
      }
    });

    testWidgets('does not call it altitude sickness without a headache', (tester) async {
      final app = await pumpScreen(tester, const AltitudeCheckScreen());
      for (final words in [
        'None of these',
        '6 hours or more',
        'Not at all',
        'Quite sick, or I have vomited',
        'Quite a lot',
        'A little',
      ]) {
        await _tap(tester, find.text(words));
      }
      final check = app.read(symptomChecksProvider).single;
      expect(check.score.total, 5);
      expect(check.score.hasAms, isFalse);
      expect(find.text('You are unwell'), findsOneWidget);
      expect(find.textContaining('mild altitude sickness'), findsNothing);
    });

    testWidgets('does not write down the height of a walk paused hours ago', (tester) async {
      for (final (age, height) in [
        (const Duration(hours: 3), null),
        (const Duration(minutes: 10), 2400),
      ]) {
        final gps = _Gps();
        final app = await pumpScreen(tester, const AltitudeCheckScreen(), gps: gps);
        await app.read(liveTrekProvider.notifier).start('kalsubai');
        gps.said.add(_fix(age, altitude: 2400));
        app.read(liveTrekProvider.notifier).pause();
        for (final words in ['None of these', '6 hours or more']) {
          await _tap(tester, find.text(words));
        }
        for (final question in Question.values) {
          await _tap(tester, find.text(question.answers.first));
        }
        expect(app.read(symptomChecksProvider).single.altitudeM, height);
        app.read(liveTrekProvider.notifier).discard();
      }
    });

    test('reads the worst answers as a reason to go down', () {
      final bad = scoreOf({for (final question in Question.values) question: 3});
      expect(headlineOf(bad), 'Go down now');
      expect(bad.isUnwell, isTrue);
      expect(headlineOf(scoreOf({})), 'No symptoms');
    });
  });

  group('the distress signal', () {
    test('flashes six times in a minute and then waits for one', () {
      var wasLit = false;
      final starts = <double>[];
      for (var ms = 0; ms < 240000; ms += 50) {
        final beat = SignalBeat.at(Duration(milliseconds: ms));
        if (beat.isLit && !wasLit) starts.add(ms / 1000);
        wasLit = beat.isLit;
      }
      expect(starts, [
        for (final round in [0, 120])
          for (var i = 0; i < 6; i++) round + i * 10.0,
      ]);
      expect(SignalBeat.at(const Duration(seconds: 59)).isPause, isFalse);
      expect(SignalBeat.at(const Duration(seconds: 60)).isPause, isTrue);
      expect(SignalBeat.at(const Duration(seconds: 90)).secondsLeft, 30);
      expect(SignalBeat.at(const Duration(seconds: 120)).round, 2);
    });

    testWidgets('drives the torch, and turns it off at the end', (tester) async {
      final told = _torch();
      await pumpScreen(tester, const LanternScreen(), as: null);
      await _tap(tester, find.text('Distress'), 1);
      await _tap(tester, find.text('Start the signal'), 1);
      told.clear();
      await letSettle(tester, 60);
      expect(told.where((on) => on).length, inInclusiveRange(5, 6));
      await _tap(tester, find.text('Stop the signal'));
      expect(find.byType(SignalView), findsNothing);
      expect(told.last, isFalse);
    });

    testWidgets('does not shine on behind another page or a locked screen', (tester) async {
      final told = _torch();
      await pumpScreen(tester, const LanternScreen(), as: null);
      await _tap(tester, find.text('Distress'), 1);
      await _tap(tester, find.text('Start the signal'), 1);
      Future<void> untilItShines() async {
        for (var i = 0; i < 400 && told.last == false; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(told.last, isTrue);
      }

      await untilItShines();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(told.last, isFalse);
      // One frame was already on its way. It does not light it again.
      await tester.pump(const Duration(milliseconds: 9));
      expect(told.last, isFalse);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await untilItShines();
      final context = tester.element(find.byType(SignalView));
      unawaited(
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await letSettle(tester, 2);
      expect(find.byType(SignalView), findsNothing);
      expect(told.last, isFalse);
    });

    testWidgets('leaves the torch to whoever wants it right afterwards', (tester) async {
      final told = _torch();
      await pumpScreen(tester, const LanternScreen(), as: null);
      await _tap(tester, find.text('Distress'), 1);
      await _tap(tester, find.text('Start the signal'), 1);
      await tester.tap(find.text('Stop the signal'));
      for (var ms = 0; ms < 400; ms += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _tap(tester, find.text('Torch'));
      expect(find.byIcon(Icons.flashlight_on_rounded), findsOneWidget);
      expect(told.last, isTrue);
    });

    testWidgets('is not what an ordinary torch is: that shines again after a lock', (tester) async {
      final told = _torch();
      await pumpScreen(tester, const LanternScreen(), as: null);
      await _tap(tester, find.text('Torch'));
      expect(told, [true]);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(told, [true, true]);
    });

    testWidgets('is asked for by the SOS page', (tester) async {
      _torch();
      final app = await pumpScreen(tester, const SizedBox());
      app.read(signalWantedProvider.notifier).ask();
      expect(app.read(signalWantedProvider), isTrue);
    });
  });

  group('the compass', () {
    /// A phone in a field of 45 microtesla that dips 40 degrees, turned to
    /// [heading] and tipped up by [tilt].
    CompassReading? at(double heading, {double tilt = 0, double pull = 9.81}) {
      const dip = 40 * math.pi / 180;
      final h = heading * math.pi / 180, p = tilt * math.pi / 180;
      // The earth as the phone lying flat would have it.
      final flat = (
        x: -45 * math.cos(dip) * math.sin(h),
        y: 45 * math.cos(dip) * math.cos(h),
        z: -45 * math.sin(dip),
      );
      Axes tip(Axes a) => (
        x: a.x,
        y: a.y * math.cos(p) + a.z * math.sin(p),
        z: -a.y * math.sin(p) + a.z * math.cos(p),
      );
      return readCompass(gravity: tip((x: 0, y: 0, z: pull)), field: tip(flat));
    }

    test('reads the same way at any tilt, flat on a hand or held up', () {
      for (var heading = 0.0; heading < 360; heading += 15) {
        for (final tilt in [0.0, 20.0, 45.0, 70.0, 90.0]) {
          final reading = at(heading, tilt: tilt)!;
          expect(turnTo(heading, reading.heading).abs(), lessThan(.01), reason: '$heading, $tilt');
          expect(reading.fieldUt, closeTo(45, .01));
          expect(reading.isDisturbed, isFalse);
        }
      }
    });

    test('says nothing while it falls, and doubts a magnet', () {
      expect(at(80, pull: .3), isNull);
      expect(readCompass(gravity: (x: 0, y: 0, z: 9.8), field: (x: 0, y: 0, z: 40)), isNull);
      expect(const CompassReading(heading: 0, fieldUt: 140).isDisturbed, isTrue);
      expect(const CompassReading(heading: 0, fieldUt: 6).isDisturbed, isTrue);
    });

    test('goes the short way over north', () {
      expect(turnTo(350, 10), 20);
      expect(turnTo(10, 350), -20);
      expect(turnTo(0, 180).abs(), 180);
      final steady = SteadyHeading()..follow(350, 1);
      var last = steady.value!;
      for (var i = 0; i < 60; i++) {
        final next = steady.follow(10, .2);
        expect(next, greaterThanOrEqualTo(last));
        last = next;
      }
      expect(wrap(last), closeTo(10, .1));
      expect(last, closeTo(370, .1), reason: 'past north, not back through south');
      expect(wholeDegrees(359.7), 0);
      expect(Bearing.of(338), Bearing.north);
      expect(Bearing.of(190), Bearing.south);
    });

    testWidgets('asks for an eight before it says anything', (tester) async {
      await pumpScreen(
        tester,
        const CompassScreen(),
        overrides: [
          compassProvider.overrideWithValue(
            () => Stream.value(const CompassReading(heading: 0, fieldUt: 0, isSettled: false)),
          ),
        ],
      );
      await letSettle(tester);
      expect(find.textContaining('Draw an eight in the air'), findsOneWidget);
      expect(find.textContaining('°'), findsNothing);
      await _tap(tester, find.byIcon(Icons.all_inclusive_rounded));
      expect(find.text('Calibrate the compass'), findsOneWidget);
    });

    testWidgets('keeps a direction and says how far off it is', (tester) async {
      final needle = StreamController<CompassReading>.broadcast();
      addTearDown(needle.close);
      Future<void> turn(double heading, [double field = 45]) async {
        for (var i = 0; i < 40; i++) {
          needle.add(CompassReading(heading: heading, fieldUt: field));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      final app = await pumpScreen(
        tester,
        const CompassScreen(),
        as: null,
        overrides: [compassProvider.overrideWithValue(() => needle.stream)],
      );
      await turn(350);
      expect(find.text('350°'), findsOneWidget);
      await _tap(tester, find.text('Keep this direction'), 1);
      expect(app.read(bearingProvider), 350);
      expect(find.text('On course'), findsOneWidget);
      await turn(20);
      expect(find.text('30° to the left'), findsOneWidget);
      await turn(20, 160);
      expect(find.textContaining('Something magnetic'), findsOneWidget);
      await _tap(tester, find.text('Let go of 350°'), 1);
      expect(app.read(bearingProvider), isNull);
    });

    testWidgets('says so when the phone has none', (tester) async {
      await pumpScreen(
        tester,
        const CompassScreen(),
        overrides: [
          compassProvider.overrideWithValue(
            () => Stream.error(PlatformException(code: 'NO_SENSOR')),
          ),
        ],
      );
      await letSettle(tester, 1);
      expect(find.text('No compass answers'), findsOneWidget);
      expect(find.text('Keep this direction'), findsNothing);
    });
  });

  group('the recap', () {
    /// The story of a walk as the screen tells it.
    RecapStory storyOf(ProviderContainer app, TrekLog log) => RecapStory.of(
      log: log,
      trek: app.read(trekByIdProvider(log.trekId)),
      treks: app.read(liveTreksProvider),
      passport: app.read(passportProvider),
    );

    testWidgets('goes on by itself, by a tap, and stops under a finger', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final log = app.read(myLogsProvider).firstWhere((log) => log.finished && !log.simulated);
      await pumpScreen(tester, RecapScreen(logId: log.id));
      expect(find.textContaining('You set out at'), findsOneWidget);
      final finger = await tester.startGesture(const Offset(300, 600));
      await letSettle(tester, 12);
      expect(find.textContaining('You set out at'), findsOneWidget, reason: 'held');
      await finger.up(timeStamp: const Duration(seconds: 12));
      await letSettle(tester, 6);
      expect(find.text('On foot'), findsOneWidget);
      await tester.tapAt(const Offset(300, 600));
      await letSettle(tester, 1);
      expect(find.text('You stood at'), findsOneWidget);
      await tester.tapAt(const Offset(40, 600));
      await letSettle(tester, 1);
      expect(find.text('On foot'), findsOneWidget, reason: 'the left edge goes back');
      await letSettle(tester, 40);
      expect(find.text('Share this picture'), findsOneWidget);
      await _tap(tester, find.text('In the journal'));
      expect(pushed.last, Routes.journalEntry(log.id));
    });

    testWidgets('stands still until the last of two fingers has gone', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final log = app.read(myLogsProvider).firstWhere((log) => log.finished && !log.simulated);
      await pumpScreen(tester, RecapScreen(logId: log.id));
      final held = find.textContaining('You set out at');
      final one = await tester.startGesture(const Offset(300, 600), pointer: 7);
      await letSettle(tester, 1);
      final two = await tester.startGesture(const Offset(100, 400), pointer: 8);
      await letSettle(tester, 1);
      await two.up(timeStamp: const Duration(seconds: 2));
      await letSettle(tester, 10);
      expect(held, findsOneWidget, reason: 'One finger is still there');
      await one.up(timeStamp: const Duration(seconds: 12));
      await letSettle(tester, 6);
      expect(held, findsNothing, reason: 'And now it goes on');
    });

    testWidgets('waits for a tap when movement is unwelcome', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final log = app.read(myLogsProvider).first;
      await pumpScreen(tester, RecapScreen(logId: log.id), still: true);
      await letSettle(tester, 15);
      expect(find.textContaining('You set out at'), findsOneWidget);
    });

    testWidgets('only measures against treks in the catalogue', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final heights = {for (final trek in app.read(treksProvider)) trek.name: trek.high.altitudeM};
      for (final log in app.read(myLogsProvider)) {
        final story = storyOf(app, log);
        for (final peak in story.below) {
          expect(heights[peak.name], peak.altitudeM);
          expect(peak.altitudeM, lessThan(log.maxAltitudeM));
        }
        if (story.above case final peak?) {
          expect(heights[peak.name], peak.altitudeM);
          expect(peak.altitudeM, greaterThan(log.maxAltitudeM));
        }
      }
    });

    testWidgets('gives a simulated walk an outline and no milestones', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final real = app.read(myLogsProvider).firstWhere((log) => log.finished);
      final log = TrekLog.fromJson({...real.toJson(), 'simulated': true});
      expect(storyOf(app, log).earned, isEmpty);
      await pumpScreen(
        tester,
        RecapScreen(logId: log.id),
        overrides: [
          myLogsProvider.overrideWithValue([log]),
        ],
      );
      for (var i = 0; i < 8 && find.text('Your stamp goes here').evaluate().isEmpty; i++) {
        await tester.tapAt(const Offset(300, 600));
        await letSettle(tester, 1);
      }
      expect(find.text('Your stamp goes here'), findsOneWidget);
      expect(find.text('You did it'), findsNothing);
    });

    testWidgets('of somebody else stays shut', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final theirs = app.read(journalProvider).firstWhere((log) => log.userId != _member);
      await pumpScreen(tester, RecapScreen(logId: theirs.id));
      expect(find.text('This walk is not in your journal'), findsOneWidget);
      await pumpScreen(tester, RecapScreen(logId: theirs.id), as: null);
      expect(find.text('Sign in to see this walk'), findsOneWidget);
    });
  });

  group('every page', () {
    const signedOut = {'sos', 'lantern', 'compass'};
    for (final role in [null, ...Role.values]) {
      for (final (look, dark, size, scale) in [
        ('in the dark', true, const Size(390, 844), 1.0),
        ('on a small phone in large letters', false, const Size(320, 640), 1.6),
      ]) {
        testWidgets('${role?.label ?? 'Signed out'}, $look', (tester) async {
          _torch(works: false);
          final semantics = tester.ensureSemantics();
          final as = role == null ? null : accountOf(role);
          final app = await pumpScreen(tester, const SizedBox(), as: as);
          final log = app.read(myLogsProvider).firstOrNull?.id ?? 'none';
          for (final (name, page) in <(String, Widget)>[
            ('trail', const TrailScreen()),
            ('sos', const SosScreen()),
            ('lantern', const LanternScreen()),
            ('compass', const CompassScreen()),
            ('check', const AltitudeCheckScreen()),
            ('recap', RecapScreen(logId: log)),
            ('recap of nothing', const RecapScreen(logId: 'gone')),
          ]) {
            if (role == null && !signedOut.contains(name)) continue;
            await pumpScreen(
              tester,
              page,
              as: as,
              dark: dark,
              size: size,
              textScale: scale,
              still: scale > 1,
            );
            expect(tester.takeException(), isNull, reason: name);
            await expectLater(tester, meetsGuideline(iOSTapTargetGuideline), reason: name);
            await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: name);
          }
          semantics.dispose();
        });
      }
    }
  });
}
