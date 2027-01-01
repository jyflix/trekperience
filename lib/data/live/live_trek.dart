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
import 'position_source.dart';
import 'simulated_walk.dart';
import 'track_filter.dart';

enum LivePhase {
  idle,
  running,
  paused,

  /// A simulated walk has reached the end of the route and waits to be
  /// finished.
  arrived,
}

/// A spot someone wanted to remember: water, a turn, a view.
class LiveMark {
  const LiveMark({
    required this.label,
    required this.km,
    required this.altitudeM,
    this.lat,
    this.lng,
  });

  final String label;
  final double km;
  final int altitudeM;
  final double? lat;
  final double? lng;

  Json toJson() => {'label': label, 'km': km, 'altitudeM': altitudeM, 'lat': ?lat, 'lng': ?lng};

  factory LiveMark.fromJson(Json j) => LiveMark(
    label: j.text('label'),
    km: j.real('km'),
    altitudeM: j.whole('altitudeM'),
    lat: j.realOrNull('lat'),
    lng: j.realOrNull('lng'),
  );
}

/// The walk this phone is recording, or playing.
class LiveTrek {
  const LiveTrek({
    this.phase = LivePhase.idle,
    this.userId,
    this.trekId,
    this.simulated = false,
    this.startedAt,
    this.startKm = 0,
    this.elapsed = Duration.zero,
    this.km = 0,
    this.altitudeM = 0,
    this.ascentM = 0,
    this.maxAltitudeM = 0,
    this.speedKmh = 0,
    this.day = 1,
    this.hour,
    this.isNight = false,
    this.trace = const [],
    this.marks = const [],
    this.waterMl = 0,
    this.drankAt = Duration.zero,
    this.fix,
    this.trouble,
    this.recovered = false,
  });

  final LivePhase phase;

  /// Whose walk it is. Someone else may be signed in meanwhile.
  final String? userId;
  final String? trekId;

  /// Played on the sofa, not walked. Say so wherever it is shown.
  final bool simulated;
  final DateTime? startedAt;

  /// How far along the route it began: 0 at the trailhead, more when tracking
  /// starts on a later day.
  final double startKm;

  /// Time on foot, without the pauses. On a simulated walk, the time the real
  /// one would have taken to this point.
  final Duration elapsed;

  /// Walked since the start.
  final double km;
  final int altitudeM;
  final int ascentM;
  final int maxAltitudeM;
  final double speedKmh;

  /// Simulated walks only: the day of the trek and the hour the light should
  /// show. [hour] is null on a real walk: use the clock.
  final int day;
  final double? hour;
  final bool isNight;

  /// A point every 50 m or so.
  final List<TrackPoint> trace;
  final List<LiveMark> marks;
  final int waterMl;

  /// The value of [elapsed] at the last drink.
  final Duration drankAt;

  /// The last good position. Null on a simulated walk, and until the sky
  /// answers.
  final Fix? fix;

  /// What is wrong with the GPS. With [LivePhase.idle] it is why the walk
  /// could not start; otherwise the walk goes on without new positions.
  final GpsTrouble? trouble;

  /// The app was closed during this walk and has picked it up again, paused.
  final bool recovered;

  bool get isOn => phase != LivePhase.idle;

  bool get isMoving => phase == LivePhase.running;

  /// Where on the route the walker is, in km from the trailhead. On a real walk
  /// this is distance walked, so a detour puts it ahead of the truth.
  double alongOf(Trek trek) => math.min(startKm + km, trek.routeKm);

  /// The last place reached, and the next one. Null before the first and after
  /// the last.
  Waypoint? reachedOn(Trek trek) {
    final along = alongOf(trek);
    Waypoint? reached;
    for (final waypoint in trek.waypoints) {
      if (waypoint.km > along + .01) break;
      reached = waypoint;
    }
    return reached;
  }

  Waypoint? nextOn(Trek trek) => trek.waypointAfter(alongOf(trek) + .01);

  Duration get sinceDrink => elapsed - drankAt;

  /// Three quarters of an hour without water is long on a climb. A simulated
  /// walk rushes through the hours, so it asks less often.
  bool get wantsWater => isMoving && sinceDrink >= Duration(minutes: simulated ? 240 : 45);

  LiveTrek copyWith({
    LivePhase? phase,
    Duration? elapsed,
    double? km,
    int? altitudeM,
    int? ascentM,
    int? maxAltitudeM,
    double? speedKmh,
    int? day,
    double? hour,
    bool? isNight,
    List<TrackPoint>? trace,
    List<LiveMark>? marks,
    int? waterMl,
    Duration? drankAt,
    Fix? fix,
    GpsTrouble? trouble,
    bool clearTrouble = false,
    bool? recovered,
  }) => LiveTrek(
    phase: phase ?? this.phase,
    userId: userId,
    trekId: trekId,
    simulated: simulated,
    startedAt: startedAt,
    startKm: startKm,
    elapsed: elapsed ?? this.elapsed,
    km: km ?? this.km,
    altitudeM: altitudeM ?? this.altitudeM,
    ascentM: ascentM ?? this.ascentM,
    maxAltitudeM: maxAltitudeM ?? this.maxAltitudeM,
    speedKmh: speedKmh ?? this.speedKmh,
    day: day ?? this.day,
    hour: hour ?? this.hour,
    isNight: isNight ?? this.isNight,
    trace: trace ?? this.trace,
    marks: marks ?? this.marks,
    waterMl: waterMl ?? this.waterMl,
    drankAt: drankAt ?? this.drankAt,
    fix: fix ?? this.fix,
    trouble: clearTrouble ? null : trouble ?? this.trouble,
    recovered: recovered ?? this.recovered,
  );

  Json toJson() => {
    'userId': userId,
    'trekId': trekId,
    'startedAt': startedAt == null ? null : writeInstant(startedAt!),
    'startKm': startKm,
    'seconds': elapsed.inSeconds,
    'km': km,
    'altitudeM': altitudeM,
    'ascentM': ascentM,
    'maxAltitudeM': maxAltitudeM,
    'trace': [for (final point in trace) point.toJson()],
    'marks': [for (final mark in marks) mark.toJson()],
    'waterMl': waterMl,
    'drankAt': drankAt.inSeconds,
  };

  /// A saved walk comes back paused: nobody knows what happened meanwhile.
  factory LiveTrek.recovered(Json j) => LiveTrek(
    phase: LivePhase.paused,
    userId: j.textOrNull('userId'),
    trekId: j.textOrNull('trekId'),
    startedAt: j.instantOrNull('startedAt'),
    startKm: j.real('startKm'),
    elapsed: Duration(seconds: j.whole('seconds')),
    km: j.real('km'),
    altitudeM: j.whole('altitudeM'),
    ascentM: j.whole('ascentM'),
    maxAltitudeM: j.whole('maxAltitudeM'),
    trace: j.objects('trace', TrackPoint.fromJson),
    marks: j.objects('marks', LiveMark.fromJson),
    waterMl: j.whole('waterMl'),
    drankAt: Duration(seconds: j.whole('drankAt')),
    recovered: true,
  );
}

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
        if (walk.trekId != null && walk.userId != null) return walk;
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

    final source = peek(positionSourceProvider);
    GpsTrouble? trouble;
    try {
      trouble = await source.prepare();
    } catch (_) {
      trouble = GpsTrouble.off;
    }
    // Someone may have tapped twice, or left, while the phone was asking.
    if (!ref.mounted || state.isOn) return false;
    if (trouble != null) {
      state = LiveTrek(trekId: trekId, trouble: trouble);
      return false;
    }
    final height = trek.altitudeAt(startKm).round();
    _filter = TrackFilter();
    _walkedBefore = Duration.zero;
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
    final trouble = await peek(positionSourceProvider).prepare().catchError((_) => GpsTrouble.off);
    if (!ref.mounted || state.phase != LivePhase.paused) return false;
    if (trouble != null) {
      state = state.copyWith(trouble: trouble);
      return false;
    }
    if (state.recovered) _filter = TrackFilter(km: state.km, ascentM: state.ascentM.toDouble());
    _walkedBefore = state.elapsed;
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
      endedAt: state.simulated ? null : now,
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
    // The filter goes on from there once the sky does give a height.
    if (_filter.altitudeM == null) _filter.ascentM += math.max(0, height - state.altitudeM);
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
    final silence = now.difference(_lastGoodFix ?? resumedAt);
    state = state.copyWith(
      // From the clock, not from counting: a sleeping phone skips beats.
      elapsed: _walkedBefore + now.difference(resumedAt),
      speedKmh: silence > const Duration(seconds: 30) ? 0 : null,
      trouble: silence > const Duration(seconds: 60) ? GpsTrouble.weak : null,
    );
    if (now.difference(_savedAt ?? resumedAt) >= const Duration(seconds: 30)) _save();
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
    final walk = state;
    peek(storeWriterProvider).write(_key, walk.toJson);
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
