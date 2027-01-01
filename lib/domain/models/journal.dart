import '../json.dart';

class TrackPoint {
  const TrackPoint({
    required this.km,
    required this.altitudeM,
    required this.t,
    this.lat,
    this.lng,
  });

  final double km;
  final int altitudeM;

  /// Seconds on foot since the start.
  final int t;

  /// Null on simulated walks.
  final double? lat;
  final double? lng;

  Json toJson() => {'km': km, 'altitudeM': altitudeM, 't': t, 'lat': ?lat, 'lng': ?lng};

  factory TrackPoint.fromJson(Json j) => TrackPoint(
    km: j.real('km'),
    altitudeM: j.whole('altitudeM'),
    t: j.whole('t'),
    lat: j.realOrNull('lat'),
    lng: j.realOrNull('lng'),
  );
}

/// One trek someone walked, or played on the sofa: see [simulated].
class TrekLog {
  const TrekLog({
    required this.id,
    required this.userId,
    required this.trekId,
    required this.startedAt,
    required this.duration,
    required this.distanceKm,
    required this.ascentM,
    required this.maxAltitudeM,
    this.trace = const [],
    this.notes = '',
    this.photos = const [],
    this.spotted = const {},
    this.viaLive = false,
    this.simulated = false,
    this.finished = true,
  });

  final String id;
  final String userId;
  final String trekId;
  final DateTime startedAt;

  /// Time on foot, without pauses and nights.
  final Duration duration;
  final double distanceKm;
  final int ascentM;
  final int maxAltitudeM;

  /// The recorded line. Empty for treks added by hand or stamped by a batch:
  /// draw the trek's own waypoints then.
  final List<TrackPoint> trace;
  final String notes;

  /// Paths to pictures on this phone.
  final List<String> photos;

  /// Birds, animals and flowers ticked off on the way.
  final Set<String> spotted;

  /// Recorded with live tracking.
  final bool viaLive;

  /// Played back on the sofa. Kept so it can be replayed, but it never counts
  /// as having been there: no stamp, no distance, no XP.
  final bool simulated;

  /// False when they turned back. Turning back still counts for distance and
  /// altitude, but earns no stamp.
  final bool finished;

  TrekLog copyWith({
    DateTime? startedAt,
    Duration? duration,
    double? distanceKm,
    int? ascentM,
    int? maxAltitudeM,
    List<TrackPoint>? trace,
    String? notes,
    List<String>? photos,
    Set<String>? spotted,
    bool? finished,
  }) => TrekLog(
    id: id,
    userId: userId,
    trekId: trekId,
    startedAt: startedAt ?? this.startedAt,
    duration: duration ?? this.duration,
    distanceKm: distanceKm ?? this.distanceKm,
    ascentM: ascentM ?? this.ascentM,
    maxAltitudeM: maxAltitudeM ?? this.maxAltitudeM,
    trace: trace ?? this.trace,
    notes: notes ?? this.notes,
    photos: photos ?? this.photos,
    spotted: spotted ?? this.spotted,
    viaLive: viaLive,
    simulated: simulated,
    finished: finished ?? this.finished,
  );

  Json toJson() => {
    'id': id,
    'userId': userId,
    'trekId': trekId,
    'startedAt': writeInstant(startedAt),
    'seconds': duration.inSeconds,
    'distanceKm': distanceKm,
    'ascentM': ascentM,
    'maxAltitudeM': maxAltitudeM,
    'trace': [for (final point in trace) point.toJson()],
    'notes': notes,
    'photos': photos,
    'spotted': [...spotted],
    'viaLive': viaLive,
    'simulated': simulated,
    'finished': finished,
  };

  factory TrekLog.fromJson(Json j) => TrekLog(
    id: j.text('id'),
    userId: j.text('userId'),
    trekId: j.text('trekId'),
    startedAt: j.instant('startedAt'),
    duration: Duration(seconds: j.whole('seconds')),
    distanceKm: j.real('distanceKm'),
    ascentM: j.whole('ascentM'),
    maxAltitudeM: j.whole('maxAltitudeM'),
    trace: j.objects('trace', TrackPoint.fromJson),
    notes: j.text('notes'),
    photos: j.texts('photos'),
    spotted: j.texts('spotted').toSet(),
    viaLive: j.flag('viaLive'),
    simulated: j.flag('simulated'),
    finished: j.flag('finished', true),
  );
}
