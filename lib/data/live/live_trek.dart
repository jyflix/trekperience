import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../store/guard.dart';
import '../store/journal.dart';
import '../store/persisted_notifier.dart';
import '../store/store_access.dart';
import '../store/treks.dart';
import '../store/users.dart';
import 'live_walk.dart';
import 'position_source.dart';
import 'simulated_walk.dart';
import 'track_filter.dart';

export 'live_walk.dart';

/// The walk being recorded. It belongs to the phone, not to a screen: leaving
/// the trail tab, or the app, does not stop it.
final liveTrekProvider = NotifierProvider<LiveTrekController, LiveTrek>(LiveTrekController.new);

/// The live walk when it is the signed-in person's own, else an idle one.
final myLiveTrekProvider = Provider<LiveTrek>((ref) {
  final live = ref.watch(liveTrekProvider);
  final me = ref.watch(currentUserProvider.select((user) => user?.id));
  return live.isOn && live.userId != me ? const LiveTrek() : live;
});

class LiveTrekController extends Notifier<LiveTrek> with StoreAccess<LiveTrek> {
  static const _key = 'live';
  static const _frame = Duration(milliseconds: 100);

  StreamSubscription<Fix>? _fixes;
  Timer? _beat;
  TrackFilter _filter = TrackFilter();

  // A real walk: time on foot before the last resume, and when that was.
  Duration _walkedBefore = Duration.zero;
  DateTime? _resumedAt;

  /// When it last stood still: paused, or closed together with the app. Null
  /// while it goes on.
  DateTime? _stoppedAt;
  DateTime? _lastGoodFix;
  DateTime? _savedAt;

  // A simulated one.
  SimulatedWalk? _walk;
  Duration _played = Duration.zero;
  int _pace = 1;

  /// How many times faster a simulated walk is playing.
  int get pace => _pace;

  @override
  LiveTrek build() {
    ref.watch(storeEpochProvider);
    ref.onDispose(_stop);
    _stop();
    try {
      final saved = ref.read(storeWriterProvider).read(_key);
      if (saved is Json) {
        final walk = LiveTrek.recovered(saved);
        if (walk.trekId != null && walk.userId != null) {
          // Saves from before this was kept say at least how long it went on.
          _stoppedAt = saved.instantOrNull('savedAt') ?? walk.startedAt?.add(walk.elapsed);
          return walk;
        }
      }
    } catch (_) {
      // A damaged save is a lost walk, not a broken app.
    }
    return const LiveTrek();
  }

  /// Starts recording [trekId], or playing it when [simulated].
  ///
  /// Returns false when the GPS cannot be used; [LiveTrek.trouble] then says
  /// why. [startKm] is where on the route the walk begins, for a later day of
  /// the trek.
  Future<bool> start(String trekId, {bool simulated = false, double startKm = 0}) async {
    guard.require(Permission.trackTreks);
    final trek = peek(trekByIdProvider(trekId));
    if (trek == null) throw const StoreRefusal(Refusal.notFound, 'That trek is gone.');
    if (state.isOn) {
      throw StoreRefusal(
        Refusal.clash,
        state.userId == me.id
            ? 'A walk is already on. Finish it first.'
            : 'Someone else’s walk is still on, on this phone. They have to finish it first.',
      );
    }

    if (simulated) {
      _walk = SimulatedWalk(trek);
      _played = Duration.zero;
      _pace = 1;
      state = LiveTrek(
        phase: LivePhase.running,
        userId: me.id,
        trekId: trekId,
        simulated: true,
        startedAt: now,
      );
      _playFrame(trek);
      _beat = Timer.periodic(_frame, (_) => _tick(trek));
      return true;
    }

    final who = me.id, source = peek(positionSourceProvider);
    GpsTrouble? trouble;
    try {
      trouble = await source.prepare(toRecord: true);
    } catch (_) {
      trouble = GpsTrouble.off;
    }
    // Someone may have tapped twice, left, or given the phone to somebody else
    // while it was asking.
    if (!ref.mounted || state.isOn || guard.user?.id != who) return false;
    if (trouble != null) {
      state = LiveTrek(trekId: trekId, trouble: trouble);
      return false;
    }
    final height = trek.altitudeAt(startKm).round();
    _filter = TrackFilter();
    _walkedBefore = Duration.zero;
    _stoppedAt = null;
    state = LiveTrek(
      phase: LivePhase.running,
      userId: me.id,
      trekId: trekId,
      startedAt: now,
      startKm: startKm,
      altitudeM: height,
      maxAltitudeM: height,
    );
    _listen(trek);
    _save();
    return true;
  }

  void pause() {
    if (state.phase != LivePhase.running) return;
    if (!state.simulated) {
      _walkedBefore = state.elapsed;
      _stoppedAt = now;
      _filter.breakOff();
    }
    _stop();
    state = state.copyWith(phase: LivePhase.paused, speedKmh: 0);
    _save();
  }

  /// Goes on after a pause, after the app was closed, or once GPS trouble is
  /// solved. Returns false when the GPS still cannot be used.
  Future<bool> resume() async {
    final trek = _trek;
    if (trek == null || state.phase != LivePhase.paused) return false;
    if (state.simulated) {
      state = state.copyWith(phase: LivePhase.running);
      _beat = Timer.periodic(_frame, (_) => _tick(trek));
      return true;
    }
    final trouble = await peek(positionSourceProvider)
        .prepare(toRecord: true)
        .catchError((_) => GpsTrouble.off);
    if (!ref.mounted || state.phase != LivePhase.paused) return false;
    if (trouble != null) {
      state = state.copyWith(trouble: trouble);
      return false;
    }
    if (state.recovered) _filter = TrackFilter(km: state.km, ascentM: state.ascentM.toDouble());
    _walkedBefore = state.elapsed;
    _stoppedAt = null;
    state = state.copyWith(phase: LivePhase.running, recovered: false, clearTrouble: true);
    _listen(trek);
    return true;
  }

  /// Plays a simulated walk [times] as fast: 1, 2 or 4.
  void setPace(int times) => _pace = times.clamp(1, 4);

  void drink(int ml) {
    if (!state.isOn) return;
    state = state.copyWith(waterMl: state.waterMl + ml, drankAt: state.elapsed);
    _save();
  }

  void mark(String label) {
    if (!state.isOn || label.trim().isEmpty) return;
    state = state.copyWith(
      marks: [
        ...state.marks,
        LiveMark(
          label: label.trim(),
          km: state.startKm + state.km,
          altitudeM: state.altitudeM,
          lat: state.fix?.lat,
          lng: state.fix?.lng,
        ),
      ],
    );
    _save();
  }

  /// Ends the walk and writes it into the journal. [complete] says whether they
  /// did what they set out to do; turning back is logged as that. Whether it
  /// was all of the trek follows from where they began and how far they came:
  /// see [Expedition].
  ///
  /// A simulated walk is kept for its replay but marked as such: no stamp and
  /// no XP.
  TrekLog finish({required bool complete}) {
    final trek = _trek;
    if (trek == null || !state.isOn) {
      throw const StoreRefusal(Refusal.tooLate, 'There is no walk to finish.');
    }
    if (state.userId != me.id) {
      throw const StoreRefusal(
        Refusal.notYours,
        'Only the person who started this walk can end it.',
      );
    }
    _stop();
    final whole = state.simulated && complete;
    final log = TrekLog(
      id: ids.next('lg'),
      userId: state.userId!,
      trekId: trek.id,
      startedAt: state.startedAt ?? now,
      duration: whole ? trek.hoursOnFoot : state.elapsed,
      distanceKm: whole ? trek.distanceKm : (state.km * 100).round() / 100,
      ascentM: whole ? trek.ascentM : state.ascentM,
      maxAltitudeM: whole ? trek.high.altitudeM : state.maxAltitudeM,
      // Somebody who jumped to the end gets the line of all of it, like their
      // figures.
      trace: whole ? _toTheEnd(trek) : state.trace,
      notes: [
        for (final mark in state.marks)
          '${mark.label}: ${mark.km.toStringAsFixed(1)} km, ${mark.altitudeM} m',
      ].join('\n'),
      viaLive: true,
      simulated: state.simulated,
      finished: complete,
      startKm: state.startKm,
      // Not when somebody remembered to end it, which may be weeks later.
      endedAt: state.simulated ? null : _stoppedAt ?? now,
    );
    peek(journalProvider.notifier).record(log);
    _forget();
    return log;
  }

  /// Ends the walk and keeps nothing.
  void discard() {
    _stop();
    _forget();
  }

  /// Clears a [LiveTrek.trouble] that kept a walk from starting.
  void dismissTrouble() {
    if (!state.isOn && state.trouble != null) state = const LiveTrek();
  }

  Trek? get _trek => switch (state.trekId) {
    final id? => peek(trekByIdProvider(id)),
    null => null,
  };

  // Simulated.

  void _tick(Trek trek) {
    _played += _frame * _pace;
    _playFrame(trek);
  }

  void _playFrame(Trek trek) {
    final moment = _walk!.at(_played);
    final height = trek.altitudeAt(moment.km);
    final from = state.trace.isEmpty ? trek.altitudeAt(0) : state.altitudeM.toDouble();
    _simClimb = state.trace.isEmpty ? 0 : _simClimb + math.max(0, height - from);
    final hours = (moment.onFoot - state.elapsed).inMilliseconds / 3600000;
    state = state.copyWith(
      phase: moment.isOver ? LivePhase.arrived : null,
      km: moment.km,
      altitudeM: height.round(),
      // The last stone says what the journal will say: the figures of the trek.
      ascentM: moment.isOver ? trek.ascentM : _simClimb.round(),
      maxAltitudeM: math.max(state.maxAltitudeM, height.round()),
      elapsed: moment.isOver ? trek.hoursOnFoot : moment.onFoot,
      speedKmh: moment.isNight || hours <= 0 ? 0 : (moment.km - state.km) / hours,
      day: moment.day,
      hour: moment.hour,
      isNight: moment.isNight,
      trace: _extended(moment.km, height.round(), moment.onFoot),
    );
    if (moment.isOver) _stop();
  }

  /// The trace of a simulated walk, with the part of the route that was never
  /// played.
  List<TrackPoint> _toTheEnd(Trek trek) {
    const step = .1;
    final trace = [...state.trace];
    final from = trace.lastOrNull?.km ?? 0;
    final steps = ((trek.routeKm - from) / step).ceil();
    for (var i = 1; i <= steps; i++) {
      final km = math.min(from + i * step, trek.routeKm);
      trace.add(
        TrackPoint(
          km: (km * 1000).round() / 1000,
          altitudeM: trek.altitudeAt(km).round(),
          t: trek.walkingTime(0, km).inSeconds,
        ),
      );
    }
    return trace;
  }

  double _simClimb = 0;

  // Real.

  void _listen(Trek trek) {
    _resumedAt = now;
    _leap = Duration.zero;
    _lastGoodFix = now;
    _fixes = peek(positionSourceProvider)
        .watch(
          title: 'On the trail: ${trek.name}',
          // The recording lives only as long as the app does.
          text: 'Recording your walk. Do not clear the app, or it stops.',
        )
        .listen((fix) => _take(fix, trek), onError: (_) => _lostGps());
    _beat = Timer.periodic(const Duration(seconds: 1), (_) => _second());
  }

  void _take(Fix fix, Trek trek) {
    // Too vague to use, so it is no better than silence.
    if (fix.accuracyM > TrackFilter.worstAccuracy) return;
    _lastGoodFix = now;
    final moved = _filter.add(fix);
    if (!moved && _filter.altitudeM == null) {
      // Standing still. It says where that is all the same.
      state = state.copyWith(fix: _filter.last, clearTrouble: true);
      return;
    }
    final along = math.min(state.startKm + _filter.km, trek.routeKm);
    // Without a height from the sky, the route knows roughly how high it is.
    final height = (_filter.altitudeM ?? trek.altitudeAt(along)).round();
    // The filter goes on from there once the sky does give a height. Measured
    // along the route on both sides: a walk that was picked up again may still
    // hold a height from the sky, and the gap between the two is no climb.
    if (_filter.altitudeM == null) {
      final before = trek.altitudeAt(math.min(state.startKm + state.km, trek.routeKm));
      _filter.ascentM += math.max(0, height - before.round());
    }
    state = state.copyWith(
      km: _filter.km,
      altitudeM: height,
      ascentM: _filter.ascentM.round(),
      maxAltitudeM: math.max(state.maxAltitudeM, height),
      speedKmh: _filter.speedKmh,
      fix: _filter.last,
      trace: _extended(_filter.km, height, state.elapsed, fix: fix),
      clearTrouble: true,
    );
  }

  void _second() {
    final resumedAt = _resumedAt;
    if (resumedAt == null) return;
    // From the clock, not from counting: a sleeping phone skips beats.
    final walked = _walkedBefore + now.difference(resumedAt);
    if (walked < state.elapsed) return _putBack(state.elapsed - walked);
    if (walked - state.elapsed > _leap) _leap = walked - state.elapsed;
    final silence = now.difference(_lastGoodFix ?? resumedAt);
    state = state.copyWith(
      elapsed: walked,
      speedKmh: silence > const Duration(seconds: 30) ? 0 : null,
      trouble: silence > const Duration(seconds: 60) ? GpsTrouble.weak : null,
    );
    if (now.difference(_savedAt ?? resumedAt) >= const Duration(seconds: 30)) _save();
  }

  /// The furthest the clock has gone between two beats.
  Duration _leap = Duration.zero;

  /// The clock of the phone was fast and has been put right. What it said before
  /// moves along, or the walk would stand still, unsaved, until it has caught up.
  void _putBack(Duration by) {
    _lastGoodFix = _lastGoodFix?.subtract(by);
    _savedAt = _savedAt?.subtract(by);
    if (by <= _leap) {
      // It had leapt ahead on the way, and nobody walked in that time.
      _leap = Duration.zero;
      state = state.copyWith(elapsed: state.elapsed - by);
      return;
    }
    _resumedAt = _resumedAt?.subtract(by);
    state = state.copyWith(startedAt: state.startedAt?.subtract(by));
  }

  /// The stream ended with an error: location was switched off or taken away
  /// while walking.
  void _lostGps() {
    pause();
    state = state.copyWith(trouble: GpsTrouble.off);
  }

  /// The trace with this place added, once it is far enough from the last one.
  /// Every step would be thousands of points a day.
  List<TrackPoint> _extended(double km, int altitudeM, Duration onFoot, {Fix? fix}) {
    final trace = state.trace;
    if (trace.isNotEmpty) {
      final last = trace.last;
      if (km - last.km < .05 && (altitudeM - last.altitudeM).abs() < 12) return trace;
    }
    return [
      ...trace,
      TrackPoint(
        km: (km * 1000).round() / 1000,
        altitudeM: altitudeM,
        t: onFoot.inSeconds,
        lat: fix?.lat,
        lng: fix?.lng,
      ),
    ];
  }

  void _save() {
    if (state.simulated) return;
    _savedAt = now;
    final walk = state, at = _stoppedAt ?? now;
    peek(storeWriterProvider).write(_key, () => {...walk.toJson(), 'savedAt': writeInstant(at)});
  }

  void _forget() {
    _walk = null;
    state = const LiveTrek();
    peek(storeWriterProvider).write(_key, () => null);
  }

  void _stop() {
    _beat?.cancel();
    _beat = null;
    unawaited(_fixes?.cancel());
    _fixes = null;
    _resumedAt = null;
  }
}
