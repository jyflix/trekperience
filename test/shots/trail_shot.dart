import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/altitude_check_screen.dart';
import 'package:trekperience/features/trail/compass_maths.dart';
import 'package:trekperience/features/trail/compass_screen.dart';
import 'package:trekperience/features/trail/compass_sensor.dart';
import 'package:trekperience/features/trail/lantern_screen.dart';
import 'package:trekperience/features/trail/recap_screen.dart';
import 'package:trekperience/features/trail/sos_screen.dart';
import 'package:trekperience/features/trail/trail_plan.dart';
import 'package:trekperience/features/trail/trail_screen.dart';

import '../support/app.dart';

/// Lets [seconds] go by in steps of a frame or so.
Future<void> _play(WidgetTester tester, double seconds) async {
  for (var t = 0.0; t < seconds; t += .05) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<ProviderContainer> _walk(
  WidgetTester tester,
  String trekId, {
  bool dark = false,
  bool still = false,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  final container = await pumpScreen(
    tester,
    const TrailScreen(),
    tab: Routes.trail,
    dark: dark,
    still: still,
    textScale: textScale,
    size: size,
  );
  await container.read(liveTrekProvider.notifier).start(trekId, simulated: true);
  await _play(tester, 1);
  return container;
}

/// Swaps the silent GPS and the stopped clock of [pumpScreen] for these.
void _bring(ProviderContainer container, {PositionSource? gps, DateTime Function()? clock}) {
  container.updateOverrides([
    jsonStoreProvider.overrideWithValue(container.read(jsonStoreProvider)),
    clockProvider.overrideWithValue(clock ?? container.read(clockProvider)),
    httpClientProvider.overrideWithValue(container.read(httpClientProvider)),
    positionSourceProvider.overrideWithValue(gps ?? container.read(positionSourceProvider)),
  ]);
}

/// A GPS that says what it is told to.
class _ScriptedGps implements PositionSource {
  _ScriptedGps({this.trouble});

  GpsTrouble? trouble;
  final _out = StreamController<Fix>.broadcast();

  void say(Fix fix) => _out.add(fix);

  @override
  Future<GpsTrouble?> prepare({bool toRecord = false}) async => trouble;

  @override
  Stream<Fix> watch({required String title, required String text}) => _out.stream;

  @override
  Future<Fix?> current({bool ask = false}) async => null;

  @override
  Stream<Fix> look() => const Stream.empty();

  @override
  Future<void> openSettings(GpsTrouble trouble) async {}
}

/// A phone that does as it is told, or one whose torch is taken.
void _torch({required bool works}) => TestDefaultBinaryMessengerBinding
    .instance
    .defaultBinaryMessenger
    .setMockMethodCallHandler(Phone.channel, (call) async => call.method == 'torch' ? works : null);

/// Signs in somebody who is out with Stanzin today.
void _joinBatch(ProviderContainer container) {
  final session = container.read(sessionProvider.notifier)..signInAs('u-stanzin');
  final batch = container.read(onTrailBatchProvider)!;
  session.signInAs(
    container
        .read(bookingsProvider)
        .firstWhere((b) => b.batchId == batch.id && !b.isCancelled && b.userId != 'u-yash')
        .userId,
  );
}

Future<void> _scroll(WidgetTester tester, double by) async {
  await tester.timedDrag(
    find.byType(CustomScrollView).first,
    Offset(0, -by),
    const Duration(milliseconds: 500),
  );
  await _play(tester, 1.2);
}

Future<void> _answer(WidgetTester tester, String words) async {
  await tester.ensureVisible(find.text(words));
  await tester.pump();
  await tester.tap(find.text(words));
  await _play(tester, 1.4);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('gps', (tester) async {
    final gps = _ScriptedGps(trouble: GpsTrouble.denied);
    var now = DateTime(2027, 1, 9, 11, 20);
    final container = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail);
    _bring(container, gps: gps, clock: () => now);
    container.read(chosenTrekProvider.notifier).choose('kalsubai');
    await _play(tester, 1);
    await shoot(tester, 'trail_gps_before');
    await tester.tap(find.text('Track with GPS'));
    await _play(tester, 1);
    await shoot(tester, 'trail_gps_refused');
    gps.trouble = null;
    await tester.tap(find.text('Try again'));
    await _play(tester, 1);
    for (var i = 0; i < 320; i++) {
      now = now.add(const Duration(seconds: 10));
      gps.say(
        Fix(
          lat: 19.58 + i * 9 / 111195,
          lng: 73.7,
          accuracyM: 6,
          altitudeM: 790 + i * 1.6,
          at: now,
        ),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await _play(tester, 1);
    await shoot(tester, 'trail_gps_walk');
    await tester.timedDrag(
      find.byType(CustomScrollView).first,
      const Offset(0, -380),
      const Duration(milliseconds: 500),
    );
    await _play(tester, 2);
    await shoot(tester, 'trail_gps_scrolled');
    container.read(liveTrekProvider.notifier).discard();
    await letSettle(tester, 1);
  });

  testWidgets('sos', (tester) async {
    await pumpScreen(tester, const SosScreen());
    await shoot(tester, 'sos_ready');
    final ring = find.byType(HoldToConfirm);
    final short = await tester.startGesture(tester.getCenter(ring));
    await _play(tester, 1.4);
    await shoot(tester, 'sos_holding');
    await short.up();
    await _play(tester, 1);
    await shoot(tester, 'sos_let_go');
    final long = await tester.startGesture(tester.getCenter(ring));
    await _play(tester, 3.2);
    await shoot(tester, 'sos_burst');
    await long.up();
    await _play(tester, .5);
    await shoot(tester, 'sos_raised_1');
    await _play(tester, 2);
    await shoot(tester, 'sos_raised_2');
    for (final i in [3, 4, 5]) {
      await tester.timedDrag(
        find.byType(CustomScrollView).first,
        const Offset(0, -560),
        const Duration(milliseconds: 500),
      );
      await _play(tester, 1.5);
      await shoot(tester, 'sos_raised_$i');
    }
  });

  testWidgets('sos elsewhere', (tester) async {
    for (final (name, size, scale) in [
      ('sos_guest', const Size(390, 844), 1.0),
      ('sos_small', const Size(320, 640), 1.6),
    ]) {
      final container = await pumpScreen(
        tester,
        const SosScreen(),
        as: null,
        size: size,
        textScale: scale,
        still: true,
      );
      container.read(sessionProvider.notifier).signInAs('u-kabir');
      container.read(flagsProvider.notifier).set(const AppFlags(sosDrill: true));
      container.read(sessionProvider.notifier).signOut();
      await letSettle(tester, 1);
      await shoot(tester, '${name}_0');
      final hold = await tester.startGesture(tester.getCenter(find.byType(HoldToConfirm)));
      await _play(tester, 3.1);
      await hold.up();
      await _play(tester, 2);
      await shoot(tester, '${name}_1');
      for (final i in [2, 3, 4]) {
        await tester.timedDrag(
          find.byType(CustomScrollView).first,
          Offset(0, -size.height * .5),
          const Duration(milliseconds: 500),
        );
        await _play(tester, 1);
        await shoot(tester, '${name}_$i');
      }
    }
  });

  testWidgets('sos answered', (tester) async {
    for (final dark in [false, true]) {
      final gps = _ScriptedGps();
      var now = DateTime(2027, 1, 9, dark ? 19 : 11, 20);
      // The walk has to be on before the screen opens.
      final shown = ValueNotifier<Widget>(const SizedBox());
      final container = await pumpScreen(
        tester,
        ValueListenableBuilder(valueListenable: shown, builder: (_, screen, _) => screen),
        as: 'u-stanzin',
        dark: dark,
      );
      _bring(container, gps: gps, clock: () => now);
      final session = container.read(sessionProvider.notifier);
      final incidents = container.read(incidentsProvider.notifier);
      final batch = container.read(onTrailBatchProvider)!;
      final member = container
          .read(bookingsProvider)
          .firstWhere((b) => b.batchId == batch.id && !b.isCancelled && b.userId != 'u-yash')
          .userId;
      session.signInAs(member);
      await container.read(liveTrekProvider.notifier).start(batch.trekId, simulated: false);
      for (var i = 0; i < 260; i++) {
        now = now.add(const Duration(seconds: 15));
        gps.say(
          Fix(
            lat: 30.05 + i * 20 / 111195,
            lng: 79.58,
            accuracyM: 12,
            altitudeM: 2330 + i * 2.1,
            at: now,
          ),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      shown.value = const SosScreen();
      await _play(tester, 1);
      final name = dark ? 'sos_dark' : 'sos_trail';
      await shoot(tester, '${name}_0');
      final hold = await tester.startGesture(tester.getCenter(find.byType(HoldToConfirm)));
      await _play(tester, 3.1);
      await hold.up();
      await _play(tester, 3);
      await shoot(tester, '${name}_1');
      final call = container.read(mySosProvider)!;
      session.signInAs('u-stanzin');
      now = now.add(const Duration(minutes: 3));
      incidents.advance(call.id, IncidentStatus.acknowledged, 'I see you. Stay where you are.');
      session.signInAs(member);
      await _play(tester, 1.8);
      await shoot(tester, '${name}_2');
      session.signInAs('u-stanzin');
      now = now.add(const Duration(minutes: 9));
      incidents.advance(call.id, IncidentStatus.responding, 'Two of us are on the way up to you.');
      session.signInAs(member);
      await _play(tester, 2);
      await shoot(tester, '${name}_3');
      await tester.timedDrag(
        find.byType(CustomScrollView).first,
        const Offset(0, -520),
        const Duration(milliseconds: 500),
      );
      await _play(tester, 1);
      await shoot(tester, '${name}_4');
      await tester.tap(find.text('I am safe'));
      await _play(tester, 1);
      await shoot(tester, '${name}_5');
      await tester.tap(find.text('Yes, I am safe'));
      await tester.timedDrag(
        find.byType(CustomScrollView).first,
        const Offset(0, 900),
        const Duration(milliseconds: 500),
      );
      await _play(tester, 2);
      await shoot(tester, '${name}_6');
      container.read(liveTrekProvider.notifier).discard();
      await letSettle(tester, 1);
      shown.dispose();
    }
  });

  testWidgets('others', (tester) async {
    await pumpScreen(tester, const TrailScreen(), tab: Routes.trail, as: 'u-ishaan');
    await shoot(tester, 'trail_empty');
    await pumpScreen(tester, const TrailScreen(), as: 'u-stanzin', dark: true);
    await shoot(tester, 'trail_leader_dark');
    final container = await _walk(tester, 'sandakphu', dark: true);
    await _play(tester, 13);
    await shoot(tester, 'trail_dark_1');
    await _play(tester, 3);
    container.read(liveTrekProvider.notifier).pause();
    await _play(tester, 1);
    await shoot(tester, 'trail_dark_2');
    container.read(sessionProvider.notifier).signInAs('u-stanzin');
    await _play(tester, 1);
    await shoot(tester, 'trail_not_mine');
    container.read(liveTrekProvider.notifier).discard();
    await letSettle(tester, 1);
  });

  testWidgets('small', (tester) async {
    const small = Size(320, 640);
    await pumpScreen(
      tester,
      const TrailScreen(),
      tab: Routes.trail,
      size: small,
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'trail_small_before');
    await tester.timedDrag(
      find.byType(CustomScrollView).first,
      const Offset(0, -420),
      const Duration(milliseconds: 400),
    );
    await _play(tester, 1);
    await shoot(tester, 'trail_small_before_2');
    final container = await _walk(
      tester,
      'dzukou-valley',
      size: small,
      textScale: 1.6,
      still: true,
    );
    await _play(tester, 9);
    await shoot(tester, 'trail_small_1');
    for (final i in [2, 3]) {
      await tester.timedDrag(
        find.byType(CustomScrollView).first,
        const Offset(0, -380),
        const Duration(milliseconds: 400),
      );
      await _play(tester, 1);
      await shoot(tester, 'trail_small_$i');
    }
    container.read(liveTrekProvider.notifier).pause();
    await _play(tester, 1);
    await shoot(tester, 'trail_small_paused');
    container.read(liveTrekProvider.notifier).discard();
    await letSettle(tester, 1);
  });

  testWidgets('before', (tester) async {
    final container = await pumpScreen(tester, const TrailScreen(), tab: Routes.trail);
    await shoot(tester, 'trail_before');
    container.read(chosenTrekProvider.notifier).choose('kashmir-great-lakes');
    await letSettle(tester);
    await shoot(tester, 'trail_before_closed');
  });

  testWidgets('walking', (tester) async {
    final container = await _walk(tester, 'kedarkantha');
    await _play(tester, 6);
    await shoot(tester, 'trail_walk_1');
    await _play(tester, 9);
    container.read(liveTrekProvider.notifier).drink(250);
    await _play(tester, 1);
    await shoot(tester, 'trail_walk_2');
    await _scroll(tester, 420);
    await shoot(tester, 'trail_walk_scrolled');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    await _play(tester, 11);
    await shoot(tester, 'trail_walk_3');
    container.read(liveTrekProvider.notifier).pause();
    await _play(tester, 1);
    await shoot(tester, 'trail_paused');
    container.read(liveTrekProvider.notifier).discard();
    await letSettle(tester, 1);
  });

  testWidgets('finishing', (tester) async {
    final container = await _walk(tester, 'kedarkantha');
    await _play(tester, 30);
    container.read(liveTrekProvider.notifier).pause();
    await _play(tester, 1);
    final hold = await tester.startGesture(tester.getCenter(find.text('Hold to finish')));
    await _play(tester, .6);
    await shoot(tester, 'trail_holding');
    await _play(tester, .7);
    await hold.up();
    await _play(tester, 1);
    await shoot(tester, 'trail_finish_sheet');
    await tester.tap(find.text('Turn back here'));
    await _play(tester, .9);
    await shoot(tester, 'trail_flag_1');
    await _play(tester, .9);
    await shoot(tester, 'trail_flag_2');
    await _play(tester, .9);
    await shoot(tester, 'trail_flag_3');
    await _play(tester, 2);
  });

  testWidgets('arrived', (tester) async {
    final container = await _walk(tester, 'harihar-fort');
    container.read(liveTrekProvider.notifier).setPace(4);
    await _play(tester, 4);
    await shoot(tester, 'trail_day_trek');
    await _scroll(tester, 330);
    await shoot(tester, 'trail_day_trek_scrolled');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    await _play(tester, 6);
    await shoot(tester, 'trail_arrived');
    await tester.tap(find.text('Plant the flag'));
    await _play(tester, 2.4);
    await shoot(tester, 'trail_flag_end');
    await _play(tester, 2);
  });

  testWidgets('lantern', (tester) async {
    _torch(works: false);
    await pumpScreen(tester, const LanternScreen());
    await shoot(tester, 'lantern_1');
    final lamp = tester.getCenter(find.byType(LanternScreen));
    final finger = await tester.startGesture(lamp);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(9, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'lantern_2');
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(-8, 9));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await shoot(tester, 'lantern_3');
    await tester.dragFrom(lamp, const Offset(0, -420));
    await _play(tester, 1);
    await shoot(tester, 'lantern_4');
    await tester.tap(find.text('Red light'));
    await _play(tester, 1);
    await shoot(tester, 'lantern_red');
    await tester.tap(find.text('Torch'));
    await _play(tester, 1);
    await tester.tap(find.text('Red light'));
    await _play(tester, 1);
    await shoot(tester, 'lantern_no_torch');
    await tester.tap(find.text('Distress'));
    await _play(tester, 1);
    await shoot(tester, 'lantern_warning');
    await tester.tap(find.text('Start the signal'));
    await _play(tester, .8);
    await shoot(tester, 'lantern_flash');
    await _play(tester, 1);
    await shoot(tester, 'lantern_ring');
    await _play(tester, 40);
    await shoot(tester, 'lantern_five');
    await _play(tester, 40);
    await shoot(tester, 'lantern_pause');
    await tester.tap(find.text('Stop the signal'));
    await _play(tester, 1);
  });

  testWidgets('lantern small', (tester) async {
    _torch(works: true);
    await pumpScreen(
      tester,
      const LanternScreen(),
      as: null,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'lantern_small_1');
    await tester.tap(find.text('Torch'));
    await _play(tester, 1);
    await shoot(tester, 'lantern_small_2');
    await tester.tap(find.text('Distress'));
    await _play(tester, 1);
    await shoot(tester, 'lantern_small_3');
    await tester.ensureVisible(find.text('Start the signal'));
    await tester.tap(find.text('Start the signal'));
    await _play(tester, 3);
    await shoot(tester, 'lantern_small_4');
  });

  testWidgets('check', (tester) async {
    for (final dark in [false, true]) {
      final n = dark ? 'check_dark' : 'check';
      final container = await pumpScreen(
        tester,
        const AltitudeCheckScreen(),
        dark: dark,
        now: DateTime(2027, 1, 9, dark ? 20 : 16, 40),
      );
      _joinBatch(container);
      await _play(tester, 1);
      await shoot(tester, '${n}_signs');
      await _answer(tester, 'None of these');
      await shoot(tester, '${n}_hours');
      await _answer(tester, 'Less than 6 hours');
      await shoot(tester, '${n}_head');
      await tester.tap(find.text('Quite a lot'));
      await _play(tester, .5);
      await shoot(tester, '${n}_head_picked');
      await _play(tester, 1);
      await _answer(tester, 'Not hungry, or a little sick');
      await _answer(tester, 'Quite a lot');
      await shoot(tester, '${n}_dizzy');
      await _answer(tester, 'A little');
      await shoot(tester, '${n}_result');
      await tester.tap(find.text('Tell Stanzin'));
      await _play(tester, 1);
      for (final i in [1, 2, 3]) {
        await _scroll(tester, 480);
        await shoot(tester, '${n}_result_$i');
      }
      await _answer(tester, 'Check again');
      await tester.ensureVisible(find.textContaining('Breathless'));
      await tester.tap(find.textContaining('Breathless'));
      await _play(tester, 4);
      await shoot(tester, '${n}_down');
      await _scroll(tester, 500);
      await shoot(tester, '${n}_down_2');
    }
  });

  testWidgets('check small', (tester) async {
    await pumpScreen(
      tester,
      const AltitudeCheckScreen(),
      as: null,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'check_small_1');
    await _answer(tester, 'None of these');
    await _answer(tester, '6 hours or more');
    await shoot(tester, 'check_small_2');
    await _answer(tester, 'Not at all');
    await _answer(tester, 'Fine, and I can eat');
    await _answer(tester, 'Not more than usual');
    await _answer(tester, 'Not at all');
    await shoot(tester, 'check_small_3');
    await _scroll(tester, 420);
    await shoot(tester, 'check_small_4');
    await tester.ensureVisible(find.text('Add an oximeter reading'));
    await _play(tester, .5);
    await tester.tap(find.text('Add an oximeter reading'));
    await _play(tester, 1);
    await shoot(tester, 'check_small_5');
    await tester.drag(find.text('Sit still for 5 minutes'), const Offset(0, -500));
    await _play(tester, 1);
    await shoot(tester, 'check_small_6');
  });

  testWidgets('compass', (tester) async {
    for (final (name, dark, hour, size, scale) in [
      ('compass', false, 11, const Size(390, 844), 1.0),
      ('compass_dark', true, 20, const Size(390, 844), 1.0),
      ('compass_small', false, 17, const Size(320, 640), 1.6),
    ]) {
      final needle = StreamController<CompassReading>.broadcast();
      addTearDown(needle.close);
      Future<void> turn(double heading, {double field = 46}) async {
        for (var i = 0; i < 30; i++) {
          needle.add(CompassReading(heading: heading, fieldUt: field));
          await tester.pump(const Duration(milliseconds: 40));
        }
      }

      await pumpScreen(
        tester,
        const CompassScreen(),
        dark: dark,
        size: size,
        textScale: scale,
        still: scale > 1,
        now: DateTime(2027, 1, 9, hour, 10),
        overrides: [compassProvider.overrideWithValue(() => needle.stream)],
      );
      await turn(238);
      await shoot(tester, '${name}_1');
      await tester.tap(find.text('Keep this direction'));
      await turn(238);
      await shoot(tester, '${name}_2');
      await turn(200);
      await shoot(tester, '${name}_3');
      await turn(2, field: 130);
      await shoot(tester, '${name}_4');
      await tester.tap(find.byIcon(Icons.all_inclusive_rounded));
      await _play(tester, 1.2);
      await shoot(tester, '${name}_5');
    }
  });

  testWidgets('compass missing', (tester) async {
    await pumpScreen(
      tester,
      const CompassScreen(),
      overrides: [
        compassProvider.overrideWithValue(
          () => Stream.value(const CompassReading(heading: 0, fieldUt: 0, isSettled: false)),
        ),
      ],
    );
    await shoot(tester, 'compass_unsettled');
    await pumpScreen(tester, const CompassScreen(), as: null);
    await _play(tester, 3);
    await shoot(tester, 'compass_missing');
    await pumpScreen(tester, const CompassScreen(), size: const Size(320, 640), textScale: 1.6);
    await _play(tester, 3);
    await shoot(tester, 'compass_missing_small');
  });

  // Every moment of four walks: one that was finished and brought milestones, one
  // that was simulated, one that turned round, and the first on a small phone.
  testWidgets('recap', (tester) async {
    for (final (name, dark, size, scale) in [
      ('recap', false, const Size(390, 844), 1.0),
      ('recap_dark', true, const Size(390, 844), 1.0),
      ('recap_sim', false, const Size(390, 844), 1.0),
      ('recap_back', false, const Size(390, 844), 1.0),
      ('recap_small', false, const Size(320, 640), 1.6),
    ]) {
      var container = await pumpScreen(tester, const SizedBox());
      final me = container.read(currentUserProvider)!.id;
      final log = container
          .read(journalProvider)
          .firstWhere(
            (log) =>
                log.userId == me &&
                log.simulated == name.endsWith('sim') &&
                log.finished != name.endsWith('back'),
            orElse: () => container.read(journalProvider).firstWhere((log) => log.userId == me),
          );
      final told = name.endsWith('sim')
          ? TrekLog.fromJson({...log.toJson(), 'simulated': true})
          : name.endsWith('back')
          ? log.copyWith(finished: false)
          : log;
      container = await pumpScreen(
        tester,
        RecapScreen(logId: log.id),
        dark: dark,
        size: size,
        textScale: scale,
        still: scale > 1,
        overrides: [
          myLogsProvider.overrideWithValue([
            told.copyWith(spotted: {...told.spotted, 'Himalayan monal', 'Grey langur', 'Red fox'}),
          ]),
        ],
      );
      for (var i = 1; i <= 6; i++) {
        if (i == 5 && scale == 1) {
          await _play(tester, 1);
          await shoot(tester, '${name}_${i}_middle');
        }
        if (i == 2) {
          await _play(tester, 1);
          await shoot(tester, '${name}_2_middle');
        }
        await _play(tester, i == 1 ? .4 : (i == 2 ? 4.4 : 3.2));
        await shoot(tester, '${name}_$i');
        if (i < 6) await tester.tapAt(Offset(size.width * .8, size.height * .6));
        await tester.pump(const Duration(milliseconds: 40));
      }
    }
  });

  testWidgets('recap missing', (tester) async {
    await pumpScreen(tester, const RecapScreen(logId: 'nobody'));
    await _play(tester, 1);
    await shoot(tester, 'recap_missing');
  });
}
