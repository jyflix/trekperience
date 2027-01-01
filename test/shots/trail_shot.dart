import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';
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
  Future<GpsTrouble?> prepare() async => trouble;

  @override
  Stream<Fix> watch({required String title, required String text}) => _out.stream;

  @override
  Future<Fix?> current({bool ask = false}) async => null;

  @override
  Future<void> openSettings(GpsTrouble trouble) async {}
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
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -420));
    await _play(tester, 2);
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
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -330));
    await _play(tester, 2);
    await shoot(tester, 'trail_day_trek_scrolled');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    await _play(tester, 6);
    await shoot(tester, 'trail_arrived');
    await tester.tap(find.text('Plant the flag'));
    await _play(tester, 2.4);
    await shoot(tester, 'trail_flag_end');
    await _play(tester, 2);
  });
}
