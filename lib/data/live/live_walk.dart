import 'dart:math' as math;

import '../../domain/domain.dart';
import '../../domain/json.dart';
import 'position_source.dart';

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
    DateTime? startedAt,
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
    startedAt: startedAt ?? this.startedAt,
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
