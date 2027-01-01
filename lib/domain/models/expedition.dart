import 'dart:math' as math;

import '../dates.dart';
import 'journal.dart';
import 'trek.dart';

/// One time somebody went on one trek, with every log they have of it.
///
/// A log can hold all of a trek, one day of it or an hour. Whoever records day
/// by day, and whoever also gets the whole trek from their batch, was still
/// there once. So the passport counts expeditions, never logs.
class Expedition {
  Expedition({required this.trekId, required this.trek, required this.logs});

  /// Sorts [logs] into expeditions, oldest first. Simulated walks are left out, and
  /// so are recordings that ended before the first steps.
  static List<Expedition> of(Iterable<TrekLog> logs, Trek? Function(String trekId) trekOf) {
    final walked = [
      for (final log in logs)
        if (!log.simulated && !(log.viaLive && log.distanceKm < .1)) log,
    ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final expeditions = <Expedition>[];
    for (final log in walked) {
      final before = expeditions
          .where(
            (expedition) =>
                expedition.trekId == log.trekId && expedition.logs.first.userId == log.userId,
          )
          .lastOrNull;
      before != null && before._goesOnWith(log)
          ? before.logs.add(log)
          : expeditions.add(Expedition(trekId: log.trekId, trek: trekOf(log.trekId), logs: [log]));
    }
    return expeditions;
  }

  final String trekId;

  /// Null when it has been taken out of the app since.
  final Trek? trek;

  /// Oldest first, and never empty.
  final List<TrekLog> logs;

  DateTime get start => logs.first.startedAt;

  /// Whatever is written from memory or by a batch tells of the trek as a whole.
  Iterable<TrekLog> get _recorded => logs.where((log) => log.viaLive);
  Iterable<TrekLog> get _told => logs.where((log) => !log.viaLive);

  /// As many days as the trek has. Bad weather can add two, but then the walk
  /// goes on from somewhere on the way and not from the trailhead.
  bool _goesOnWith(TrekLog log) {
    final days = math.max(1, trek?.days ?? 1);
    final since = start.daysUntil(log.startedAt);
    return since < days || (log.startKm > .5 && since < days + 2);
  }

  /// The log that earned the stamp: the first recording that reached the
  /// highest point or the end of the route, else the trek as it was told. Null
  /// while neither has happened.
  TrekLog? get stampedBy =>
      _recorded.where((log) => _gotThere(log, trek)).firstOrNull ??
      _told.where((log) => log.finished).firstOrNull;

  bool get isDone => stampedBy != null;

  /// What was recorded adds up. The whole trek told beside it is the same
  /// walk once more, so the larger of the two counts.
  double get km => math.max(
    _recorded.fold(0, (sum, log) => sum + log.distanceKm),
    _told.fold(0, (most, log) => math.max(most, log.distanceKm)),
  );

  int get ascentM => math.max(
    _recorded.fold(0, (sum, log) => sum + log.ascentM),
    _told.fold(0, (most, log) => math.max(most, log.ascentM)),
  );

  Duration get duration {
    final recorded = _recorded.fold(Duration.zero, (sum, log) => sum + log.duration);
    return _told.fold(recorded, (most, log) => log.duration > most ? log.duration : most);
  }

  int get highestM => logs.fold(0, (best, log) => math.max(best, log.maxAltitudeM));

  /// Nights between the first and the last day on foot, and never more than
  /// the trek has.
  int get nights {
    final most = math.max(0, (trek?.days ?? 1) - 1);
    if (_told.any((log) => log.finished)) return most;
    final recorded = _recorded;
    if (recorded.isEmpty) return 0;
    // Logs from before the end was kept: one recording that holds all of it.
    if (recorded.any((log) => log.endedAt == null && _isAllOf(log.distanceKm))) return most;
    final last = recorded
        .map((log) => log.endedAt ?? log.startedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return recorded.first.startedAt.daysUntil(last).clamp(0, most);
  }

  /// The recordings alone hold the trek, near enough: a phone in a pocket
  /// misses a part of every walk.
  bool get isRecordedWhole =>
      _recorded.any((log) => _gotThere(log, trek)) &&
      _isAllOf(_recorded.fold(0, (sum, log) => sum + log.distanceKm));

  bool _isAllOf(double km) => trek != null && km >= trek!.distanceKm * .8;

  /// All of it as if it were one log, under the name of the one that earned the
  /// stamp.
  late final TrekLog asOne = _merged();

  TrekLog _merged() {
    final best = stampedBy ?? logs.first;
    return logs.length == 1
        ? best
        : TrekLog(
            id: best.id,
            userId: best.userId,
            trekId: trekId,
            startedAt: start,
            duration: duration,
            distanceKm: km,
            ascentM: ascentM,
            maxAltitudeM: highestM,
            finished: isDone,
          );
  }

  static bool _gotThere(TrekLog log, Trek? trek) {
    if (!log.finished) return false;
    if (trek == null || trek.waypoints.isEmpty) return true;
    if (log.distanceKm < .3) return false;
    final heights = trek.waypoints.map((place) => place.altitudeM);
    final high = heights.reduce(math.max), low = heights.reduce(math.min);
    // The height a phone measures is off by some tens of metres.
    final top = high - ((high - low) * .1).clamp(5, 80);
    // On a way that begins at its highest point, standing there is no feat.
    if (trek.waypoints.first.altitudeM < top && log.maxAltitudeM >= top) return true;
    final reached = log.startKm + log.distanceKm;
    return reached >= trek.routeKm - math.max(.5, log.distanceKm * .05);
  }
}
