import 'dart:async';
import 'dart:math' as math;

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/live/daylight.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/live/simulated_walk.dart';
import 'package:trekperience/data/live/track_filter.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/guard.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';

/// A GPS that says what it is told to.
class _ScriptedGps implements PositionSource {
  GpsTrouble? trouble;
  StreamController<Fix>? _out;
  int opened = 0;

  bool get isListenedTo => _out?.hasListener ?? false;

  void say(Fix fix) => _out!.add(fix);

  void fail() => _out!.addError(StateError('switched off'));

  @override
  Future<GpsTrouble?> prepare({bool toRecord = false}) async => trouble;

  @override
  Stream<Fix> watch({required String title, required String text}) {
    opened++;
    return (_out = StreamController<Fix>()).stream;
  }

  @override
  Future<Fix?> current({bool ask = false}) async => null;

  @override
  Stream<Fix> look() => const Stream.empty();

  @override
  Future<void> openSettings(GpsTrouble trouble) async {}
}

final _start = DateTime(2027, 1, 9, 7);
final _trek = catalogTreks.firstWhere((trek) => trek.days > 2);

/// Metres north of Brahmatal's trailhead, as a position.
Fix _north(double metres, DateTime at, {double accuracy = 6, double? height}) =>
    Fix(lat: 30.05 + metres / 111195, lng: 79.58, accuracyM: accuracy, altitudeM: height, at: at);

class _World {
  _World(this.async, {MemoryJsonStore? store, String as = 'u-ananya'})
    : store = store ?? MemoryJsonStore(),
      _clockStart = async.elapsed {
    container = ProviderContainer(
      overrides: [
        jsonStoreProvider.overrideWithValue(this.store),
        clockProvider.overrideWithValue(() => now),
        positionSourceProvider.overrideWithValue(gps),
      ],
    );
    container.read(sessionProvider.notifier).signInAs(as);
    async.flushMicrotasks();
  }

  final FakeAsync async;
  final MemoryJsonStore store;
  final Duration _clockStart;
  final gps = _ScriptedGps();
  late final ProviderContainer container;

  /// How far the clock of the phone is ahead of the time.
  Duration fast = Duration.zero;

  DateTime get now => _start.add(async.elapsed - _clockStart + fast);

  LiveTrek get live => container.read(liveTrekProvider);

  LiveTrekController get control => container.read(liveTrekProvider.notifier);

  void pass(Duration time) => async.elapse(time);

  /// Walks north at [speed] metres a second, with a fix every four seconds.
  void walk(Duration time, {double speed = 1.1, double climb = 0}) {
    for (var s = 0; s < time.inSeconds; s += 4) {
      pass(const Duration(seconds: 4));
      _metres += speed * 4;
      _height += climb * 4;
      gps.say(_north(_metres, now, height: _height));
      async.flushMicrotasks();
    }
  }

  double _metres = 0;
  double _height = 2000;

  void close() {
    container.dispose();
    async.flushMicrotasks();
  }
}

void _inWorld(void Function(_World world) body, {String as = 'u-ananya'}) => fakeAsync((async) {
  final world = _World(async, as: as);
  body(world);
  world.close();
});

void main() {
  group('walking time', () {
    test('of a whole route is what the itinerary says', () {
      for (final trek in catalogTreks) {
        final told = trek.hoursOnFoot.inMinutes * trek.routeKm / trek.distanceKm;
        final worked = trek.walkingTime(0, trek.routeKm).inMinutes;
        // Unless the itinerary is slower than anyone walks: then it holds
        // tea stops, and the pace is capped.
        expect(worked, lessThanOrEqualTo(told * 1.02 + 1), reason: trek.id);
        expect(worked, greaterThan(told * .5), reason: trek.id);
      }
    });

    test('is longer going up than coming down', () {
      for (final trek in catalogTreks) {
        final top = trek.waypoints.reduce((a, b) => a.altitudeM >= b.altitudeM ? a : b);
        if (top.km <= 0 || top.altitudeM - trek.waypoints.first.altitudeM < 200) continue;
        expect(
          trek.walkingTime(0, top.km),
          greaterThan(trek.walkingTime(top.km, 0)),
          reason: trek.id,
        );
      }
    });
  });

  group('a simulated walk', () {
    test('goes from the trailhead to the end of every trek, never backwards', () {
      for (final trek in catalogTreks) {
        final walk = SimulatedWalk(trek);
        expect(walk.length.inSeconds, inInclusiveRange(39, 91), reason: trek.id);
        var km = -1.0, day = 1;
        for (var t = Duration.zero; t <= walk.length; t += const Duration(milliseconds: 250)) {
          final moment = walk.at(t);
          expect(moment.km, greaterThanOrEqualTo(km), reason: trek.id);
          expect(moment.day, greaterThanOrEqualTo(day), reason: trek.id);
          expect(moment.hour, inInclusiveRange(0, 24), reason: trek.id);
          km = moment.km;
          day = moment.day;
        }
        expect(walk.at(Duration.zero).km, 0);
        final end = walk.at(walk.length);
        expect(end.km, closeTo(trek.routeKm, .01), reason: trek.id);
        expect(end.isOver, isTrue);
        expect(day, lessThanOrEqualTo(trek.days), reason: trek.id);
      }
    });

    test('ends, is logged as simulated and earns nothing', () {
      _inWorld((w) {
        final before = w.container.read(currentUserProvider)!.xp;
        final stamps = w.container.read(passportProvider).stamps.length;
        w.control.start(_trek.id, simulated: true);
        w.async.flushMicrotasks();
        expect(w.live.phase, LivePhase.running);
        expect(w.live.altitudeM, _trek.waypoints.first.altitudeM);

        w.pass(const Duration(seconds: 20));
        expect(w.live.km, greaterThan(0));
        expect(w.live.hour, isNotNull);

        w.pass(const Duration(seconds: 80));
        expect(w.live.phase, LivePhase.arrived);
        expect(w.live.alongOf(_trek), closeTo(_trek.routeKm, .01));
        expect(w.live.maxAltitudeM, closeTo(_trek.high.altitudeM, 60));
        expect(w.live.nextOn(_trek), isNull);

        final shown = w.live;
        final log = w.control.finish(complete: true);
        expect(log.simulated, isTrue);
        expect(log.distanceKm, _trek.distanceKm);
        expect((log.duration, log.ascentM), (shown.elapsed, shown.ascentM));
        expect(log.trace.length, greaterThan(20));
        expect(w.live.isOn, isFalse);
        expect(w.container.read(myLogsProvider).map((l) => l.id), contains(log.id));
        expect(w.container.read(currentUserProvider)!.xp, before);
        expect(w.container.read(passportProvider).stamps, hasLength(stamps));
      });
    });

    test('left for the end keeps the line of the whole route', () {
      _inWorld((w) {
        w.control.start(_trek.id, simulated: true);
        w.pass(const Duration(seconds: 6));
        final played = w.live.km;
        expect(played, lessThan(_trek.routeKm / 2));
        final log = w.control.finish(complete: true);
        expect(log.distanceKm, _trek.distanceKm);
        expect(log.trace.last.km, closeTo(_trek.routeKm, .01));
        expect(log.trace.last.altitudeM, _trek.waypoints.last.altitudeM);
        final heights = [for (final point in log.trace) point.altitudeM];
        expect(heights.reduce(math.max), closeTo(_trek.high.altitudeM, 30));
        for (var i = 1; i < log.trace.length; i++) {
          expect(log.trace[i].km, greaterThanOrEqualTo(log.trace[i - 1].km));
          expect(log.trace[i].t, greaterThanOrEqualTo(log.trace[i - 1].t));
        }
        // Somebody who turns back keeps what they saw.
        w.control.start(_trek.id, simulated: true);
        w.pass(const Duration(seconds: 6));
        expect(w.control.finish(complete: false).trace.last.km, closeTo(played, .2));
      });
    });

    test('stands still while paused and goes faster when told to', () {
      _inWorld((w) {
        w.control.start(_trek.id, simulated: true);
        w.pass(const Duration(seconds: 5));
        w.control.pause();
        final km = w.live.km;
        w.pass(const Duration(seconds: 30));
        expect(w.live.km, km);
        w.control.resume();
        w.control.setPace(4);
        w.pass(const Duration(seconds: 23));
        expect(w.live.phase, LivePhase.arrived);
      });
    });
  });

  group('the filter', () {
    test('does not walk a phone that lies still', () {
      final filter = TrackFilter();
      final random = math.Random(4);
      for (var i = 0; i < 900; i++) {
        filter.add(
          Fix(
            lat: 30.05 + (random.nextDouble() - .5) * 8 / 111195,
            lng: 79.58 + (random.nextDouble() - .5) * 8 / 96000,
            accuracyM: 12,
            altitudeM: 2500 + (random.nextDouble() - .5) * 12,
            at: _start.add(Duration(seconds: i * 4)),
          ),
        );
      }
      expect(filter.km, lessThan(.05));
      expect(filter.ascentM, lessThan(10));
      expect(filter.altitudeM, closeTo(2500, 5));
    });

    test('measures a walk, whatever the noise', () {
      final filter = TrackFilter();
      final random = math.Random(7);
      for (var i = 0; i <= 900; i++) {
        filter.add(
          _north(
            i * 4.0 + (random.nextDouble() - .5) * 5,
            _start.add(Duration(seconds: i * 4)),
            accuracy: 8,
            height: 2000 + i * .5 + (random.nextDouble() - .5) * 10,
          ),
        );
      }
      expect(filter.km, closeTo(3.6, .15));
      expect(filter.ascentM, closeTo(450, 30));
      expect(filter.speedKmh, closeTo(3.6, 1));
    });

    test('ignores a vague fix, a jump and a jeep', () {
      final filter = TrackFilter()..add(_north(0, _start));
      expect(
        filter.add(_north(300, _start.add(const Duration(minutes: 5)), accuracy: 80)),
        isFalse,
      );
      expect(filter.km, 0);
      // 2 km in ten seconds, and back.
      filter.add(_north(2000, _start.add(const Duration(seconds: 10))));
      filter.add(_north(5, _start.add(const Duration(seconds: 20))));
      expect(filter.km, 0);
      for (var i = 1; i < 60; i++) {
        filter.add(_north(5 + i * 48.0, _start.add(Duration(seconds: 20 + i * 4))));
      }
      expect(filter.km, 0, reason: '43 km/h is a road, not a trail');
    });
  });

  group('a real walk', () {
    test('records distance, climb and time, and earns XP', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        expect(w.live.phase, LivePhase.running);
        final before = w.container.read(currentUserProvider)!.xp;
        w.walk(const Duration(minutes: 30), climb: .1);
        expect(w.live.km, closeTo(1.98, .1));
        expect(w.live.ascentM, closeTo(180, 25));
        expect(w.live.elapsed.inMinutes, 30);
        expect(w.live.hour, isNull);
        expect(w.live.fix, isNotNull);
        expect(w.live.trace.length, inInclusiveRange(20, 60));

        final log = w.control.finish(complete: false);
        expect(log.simulated, isFalse);
        expect(log.viaLive, isTrue);
        expect(log.finished, isFalse);
        expect(log.trace.last.lat, isNotNull);
        expect(
          w.container.read(currentUserProvider)!.xp,
          before + (log.distanceKm * 5 + log.ascentM / 20).round(),
        );
        expect(w.gps.isListenedTo, isFalse, reason: 'GPS left on empties a battery');
      });
    });

    test('keeps where on the route it began and when it ended', () {
      _inWorld((w) {
        w.control.start(_trek.id, startKm: 7);
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 30));
        final log = w.control.finish(complete: true);
        expect(log.startKm, 7);
        expect(log.trace.first.km, lessThan(.1));
        expect(log.endedAt, w.now);
      });
    });

    test('ended at once is no trek, whatever they say', () {
      _inWorld((w) {
        final before = w.container.read(passportProvider).totals;
        final xp = w.container.read(currentUserProvider)!.xp;
        w.control.start('hampta-pass');
        w.async.flushMicrotasks();
        w.pass(const Duration(seconds: 2));
        w.control.finish(complete: true);
        final after = w.container.read(passportProvider).totals;
        expect((after.treks, after.nights), (before.treks, before.nights));
        expect(w.container.read(currentUserProvider)!.xp, xp);
      });
    });

    test('a pause stops the clock and the GPS, and a drive in it is not walked', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 10));
        final km = w.live.km;
        w.control.pause();
        expect(w.gps.isListenedTo, isFalse);
        w.pass(const Duration(hours: 1));
        expect(w.live.elapsed.inMinutes, 10);

        w._metres += 20000;
        w.control.resume();
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 5));
        expect(w.live.km - km, closeTo(.33, .03));
        expect(w.live.elapsed.inMinutes, 15);
      });
    });

    for (final when in ['from the start', 'for a while']) {
      test('a clock that was half an hour fast $when counts nobody as walking longer', () {
        _inWorld((w) {
          const off = Duration(minutes: 30);
          final began = w.now;
          if (when == 'from the start') w.fast = off;
          w.control.start(_trek.id);
          w.async.flushMicrotasks();
          for (final fast in [w.fast, off, Duration.zero]) {
            w.fast = fast;
            w.pass(const Duration(minutes: 1));
          }
          expect(w.live.elapsed.inSeconds, closeTo(180, 5));
          expect(w.live.startedAt!.difference(began).inSeconds.abs(), lessThan(5));
        });
      });
    }

    test('a lift up the hill during a pause is not climbed', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 10), climb: .1);
        final climbed = w.live.ascentM;
        w.control.pause();
        w.pass(const Duration(hours: 1));
        w._height += 800;
        w.control.resume();
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 5), climb: .1);
        expect(w.live.ascentM - climbed, closeTo(30, 15));
        expect(w.live.altitudeM, closeTo(w._height, 20));
      });
    });

    test('forgotten and ended two weeks later, it ended when it stood still', () {
      fakeAsync((async) {
        void endLater(_World w, Duration walked) {
          w.pass(const Duration(days: 14));
          // Water and marks are for the walk, and do not wake it up.
          w.control.drink(250);
          final nights = w.container.read(passportProvider).totals.nights;
          final log = w.control.finish(complete: false);
          final stopped = log.startedAt.add(walked);
          expect(log.endedAt!.difference(stopped).inSeconds.abs(), lessThan(40));
          expect(w.container.read(passportProvider).totals.nights, nights);
        }

        final first = _World(async);
        first.control.start(_trek.id);
        async.flushMicrotasks();
        first.walk(const Duration(minutes: 20));
        first.control.pause();
        endLater(first, const Duration(minutes: 20));

        // The same when the phone closed the app, and when it did so twice.
        first.control.start(_trek.id);
        async.flushMicrotasks();
        first.walk(const Duration(minutes: 10));
        first.close();
        final began = first.now.subtract(const Duration(minutes: 10));
        final second = _World(async, store: first.store);
        expect(second.live.startedAt, began);
        second.control.mark('Gate');
        async.flushMicrotasks();
        second.close();
        final third = _World(async, store: first.store);
        endLater(third, const Duration(minutes: 10));
        third.close();
      });
    });

    test('says why it cannot start, and starts once it can', () {
      for (final trouble in [GpsTrouble.off, GpsTrouble.denied, GpsTrouble.blocked]) {
        _inWorld((w) {
          w.gps.trouble = trouble;
          bool? started;
          w.control.start(_trek.id).then((ok) => started = ok);
          w.async.flushMicrotasks();
          expect(started, isFalse);
          expect(w.live.isOn, isFalse);
          expect(w.live.trouble, trouble);

          w.gps.trouble = null;
          w.control.start(_trek.id);
          w.async.flushMicrotasks();
          expect(w.live.phase, LivePhase.running);
          expect(w.live.trouble, isNull);
        });
      }
    });

    test('notices when the sky goes quiet and when it is back', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 2));
        w.pass(const Duration(seconds: 90));
        expect(w.live.trouble, GpsTrouble.weak);
        expect(w.live.phase, LivePhase.running);
        expect(w.live.speedKmh, 0);
        w.walk(const Duration(seconds: 8));
        expect(w.live.trouble, isNull);
      });
    });

    test('knows that a rest is not a lost sky, with or without a height', () {
      for (final height in [2000.0, null]) {
        _inWorld((w) {
          w.control.start(_trek.id);
          w.async.flushMicrotasks();
          for (var i = 0; i < 90; i++) {
            w.pass(const Duration(seconds: 4));
            // Two minutes of walking, then tea.
            w.gps.say(_north(math.min(i, 30) * 4.4, w.now, height: height));
            w.async.flushMicrotasks();
          }
          expect(w.live.trouble, isNull);
          expect(w.live.fix!.at, w.now, reason: 'an SOS asks where they are now');
          final km = w.live.km;
          // Vague positions are as good as none.
          for (var i = 0; i < 20; i++) {
            w.pass(const Duration(seconds: 4));
            w.gps.say(_north(3000, w.now, accuracy: 2000));
            w.async.flushMicrotasks();
          }
          expect(w.live.trouble, GpsTrouble.weak);
          expect(w.live.km, km);
        });
      }
    });

    test('keeps the climb so far when the sky gives its first height', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        var metres = 0.0;
        void step(double? height) {
          w.pass(const Duration(seconds: 4));
          w.gps.say(_north(metres += 4.4, w.now, height: height));
          w.async.flushMicrotasks();
        }

        for (var i = 0; i < 360; i++) {
          step(null);
        }
        final climbed = w.live.ascentM;
        expect(climbed, greaterThan(50));
        step(2600);
        expect(w.live.ascentM, climbed);
        for (var i = 0; i < 100; i++) {
          step(2600.0 + i);
        }
        expect(w.live.ascentM, closeTo(climbed + 95, 15));
      });
    });

    test('pauses when location is switched off on the way', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 2));
        w.gps.fail();
        w.async.flushMicrotasks();
        expect(w.live.phase, LivePhase.paused);
        expect(w.live.trouble, GpsTrouble.off);
        expect(w.live.km, greaterThan(0), reason: 'what was walked stays');
      });
    });

    test('survives the app being killed', () {
      fakeAsync((async) {
        final first = _World(async);
        first.control.start(_trek.id);
        async.flushMicrotasks();
        first.control.drink(250);
        first.control.mark('Spring');
        first.walk(const Duration(minutes: 10), climb: .1);
        final km = first.live.km;
        first.close();

        final second = _World(async, store: first.store);
        expect(second.live.phase, LivePhase.paused);
        expect(second.live.recovered, isTrue);
        expect(second.live.km, closeTo(km, .05));
        expect(second.live.waterMl, 250);
        expect(second.live.marks.single.label, 'Spring');

        second.control.resume();
        async.flushMicrotasks();
        second.walk(const Duration(minutes: 5));
        expect(second.live.recovered, isFalse);
        expect(second.live.km, closeTo(km + .33, .06));
        final log = second.control.finish(complete: true);
        expect(log.notes, contains('Spring'));
        second.close();

        final third = _World(async, store: first.store);
        expect(third.live.isOn, isFalse);
        third.close();
      });
    });

    test('a height from the sky before the app was killed is no climb after it', () {
      fakeAsync((async) {
        final first = _World(async);
        first.control.start(_trek.id);
        async.flushMicrotasks();
        // Well below where the route starts by the map.
        first._height = _trek.waypoints.first.altitudeM - 700;
        first.walk(const Duration(minutes: 10));
        final climbed = first.live.ascentM;
        first.close();

        final second = _World(async, store: first.store);
        second.control.resume();
        async.flushMicrotasks();
        // This time the sky gives a place and no height.
        for (var metres = 700.0; metres < 1000; metres += 5) {
          second.pass(const Duration(seconds: 4));
          second.gps.say(_north(metres, second.now));
          async.flushMicrotasks();
        }
        expect(second.live.ascentM - climbed, lessThan(200));
        second.close();
      });
    });

    test('belongs to whoever started it', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        w.container.read(sessionProvider.notifier).signInAs('u-stanzin');
        expect(w.live.isOn, isTrue, reason: 'the walk goes on');
        expect(w.container.read(myLiveTrekProvider).isOn, isFalse);
        expect(
          () => w.control.start(_trek.id, simulated: true),
          throwsA(isA<StoreRefusal>().having((r) => r.reason, 'reason', Refusal.clash)),
        );
        expect(
          () => w.control.finish(complete: true),
          throwsA(isA<StoreRefusal>().having((r) => r.reason, 'reason', Refusal.notYours)),
        );
        w.control.discard();
      });
    });

    test('is for members', () {
      _inWorld(as: 'u-ishaan', (w) {
        expect(() => w.control.start(_trek.id), throwsA(isA<PermissionDenied>()));
        expect(w.live.isOn, isFalse);
      });
    });

    test('knows when it is time to drink', () {
      _inWorld((w) {
        w.control.start(_trek.id);
        w.async.flushMicrotasks();
        w.walk(const Duration(minutes: 44));
        expect(w.live.wantsWater, isFalse);
        w.walk(const Duration(minutes: 2));
        expect(w.live.wantsWater, isTrue);
        w.control.drink(200);
        expect(w.live.wantsWater, isFalse);
        expect(w.live.waterMl, 200);
      });
    });
  });

  group('daylight', () {
    // About 1,000 m up and down again in a day.
    final fort = _trek.copyWith(
      days: 1,
      distanceKm: 10,
      itinerary: const [
        TrekDay(day: 1, title: 'Up and down', km: 10, hours: 7, fromM: 600, toM: 600),
      ],
      waypoints: const [
        Waypoint(name: 'Base', km: 0, altitudeM: 600, kind: WaypointKind.village),
        Waypoint(name: 'Top', km: 5, altitudeM: 1600, kind: WaypointKind.summit),
        Waypoint(name: 'Base', km: 10, altitudeM: 600, kind: WaypointKind.village),
      ],
    );

    LiveTrek at(double km, {double? hour}) =>
        LiveTrek(phase: LivePhase.running, trekId: fort.id, km: km, hour: hour);

    test('runs out at sunset', () {
      final morning = Daylight.of(at(0), fort, DateTime(2027, 1, 9, 8));
      expect(morning.left, greaterThan(const Duration(hours: 9)));
      expect(morning.isDark, isFalse);
      final evening = Daylight.of(at(0), fort, DateTime(2027, 1, 9, 19));
      expect(evening.left, Duration.zero);
      expect(evening.isDark, isTrue);
    });

    test('asks a day walker to turn sooner the later they are', () {
      final early = Daylight.of(at(1), fort, DateTime(2027, 1, 9, 8)).turnBackBy!;
      final late = Daylight.of(at(1), fort, DateTime(2027, 1, 9, 16, 30)).turnBackBy!;
      expect(early.isAfter(DateTime(2027, 1, 9, 10)), isTrue);
      expect(early.hour, lessThan(17));
      expect(late.difference(DateTime(2027, 1, 9, 16, 30)), lessThan(const Duration(hours: 1)));
    });

    test('never lets anyone turn later than the trek’s own note says', () {
      for (final (id, km, hour, latest, reason) in [
        // "Turn back by 1 pm to clear the gate by 5 pm."
        ('kumara-parvatha', 5.8, 12, 13.0, TurnFor.ownHour),
        ('kumara-parvatha', 5.8, 13, 13.0, TurnFor.ownHour),
        // "Turn back by noon."
        ('saddle-peak', 8.0, 11, 12.0, TurnFor.ownHour),
        // "Turn back in time to reach Mullodi by 5 pm."
        ('kudremukh', 8.0, 13, 15.0, TurnFor.closing),
        ('kalsubai', 2.0, 9, 17.0, TurnFor.dark),
      ]) {
        final trek = catalogTreks.firstWhere((trek) => trek.id == id);
        for (final month in [1, 4, 10]) {
          final now = DateTime(2027, month, 9, hour);
          final light = Daylight.of(LiveTrek(phase: LivePhase.running, km: km), trek, now);
          final by = light.turnBackBy!;
          expect(by.hour + by.minute / 60, lessThanOrEqualTo(latest), reason: '$id in $month');
          expect(light.turnFor, reason, reason: '$id in $month');
        }
      }
    });

    test('goes by the walk’s own hour when it is simulated', () {
      final dusk = Daylight.of(at(1, hour: 17.5), fort, DateTime(2027, 1, 9, 8));
      expect(dusk.left, lessThan(const Duration(hours: 1)));
    });
  });
}
