import 'dart:math' as math;

import '../wording.dart';
import 'expedition.dart';
import 'journal.dart';
import 'ritu.dart';
import 'trek.dart';

/// Cap colours on Indian milestones, easiest first. The same five that mark
/// roles.
enum MilestoneCap { orange, yellow, green, blue, black }

/// A trek they finished, and when they first did.
class Stamp {
  const Stamp({required this.trekId, required this.logId, required this.date, required this.times});

  final String trekId;

  /// The log that earned it the first time: the day they stood at the top, or
  /// the whole trek.
  final String logId;
  final DateTime date;
  final int times;
}

class Milestone {
  const Milestone({
    required this.id,
    required this.title,
    required this.detail,
    required this.cap,
    required this.progress,
    this.unlockedAt,
  });

  final String id;
  final String title;
  final String detail;
  final MilestoneCap cap;

  /// 0 to 1.
  final double progress;
  final DateTime? unlockedAt;

  bool get unlocked => unlockedAt != null;
}

class PassportTotals {
  const PassportTotals({
    required this.treks,
    required this.km,
    required this.ascentM,
    required this.nights,
    required this.highestM,
    required this.regions,
  });

  /// Finished treks, counting repeats.
  final int treks;
  final double km;
  final int ascentM;
  final int nights;
  final int highestM;
  final Set<TrekRegion> regions;
}

/// Everything someone has earned, worked out from their logs each time so it
/// can never disagree with them.
class Passport {
  const Passport({
    required this.stamps,
    required this.milestones,
    required this.totals,
    this.expeditions = const [],
  });

  factory Passport.of(String userId, Iterable<TrekLog> logs, Iterable<Trek> treks) {
    final walk = _Walk(
      logs: [
        for (final log in logs)
          if (log.userId == userId && !log.simulated) log,
      ]..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
      treks: {for (final trek in treks) trek.id: trek},
    );
    return Passport(
      expeditions: walk.expeditions,
      stamps: walk.stamps,
      milestones: [for (final goal in _goals) goal.measure(walk)],
      totals: PassportTotals(
        treks: walk.finished.length,
        km: walk.km,
        ascentM: walk.expeditions.fold(0, (sum, expedition) => sum + expedition.ascentM),
        nights: walk.nights,
        highestM: walk.highestM,
        regions: walk.regions,
      ),
    );
  }

  /// Newest first.
  final List<Stamp> stamps;

  /// In the order they are usually earned within each group.
  final List<Milestone> milestones;
  final PassportTotals totals;

  /// Every time they went on a trek, oldest first.
  final List<Expedition> expeditions;

  /// The expedition that [logId] belongs to. Null for a simulated walk, and for a
  /// recording that ended before the first steps.
  Expedition? expeditionOf(String logId) =>
      expeditions.where((expedition) => expedition.logs.any((log) => log.id == logId)).firstOrNull;
}

/// A set of logs, oldest first, and the questions milestones ask of it.
class _Walk {
  _Walk({required this.logs, required this.treks});

  final List<TrekLog> logs;
  final Map<String, Trek> treks;

  late final List<Expedition> expeditions = Expedition.of(logs, (trekId) => treks[trekId]);

  _Walk upTo(int count) => _Walk(logs: logs.sublist(0, count), treks: treks);

  Iterable<Expedition> get finished => expeditions.where((expedition) => expedition.isDone);

  double get km => expeditions.fold(0, (sum, expedition) => sum + expedition.km);

  int get highestM =>
      expeditions.fold(0, (best, expedition) => math.max(best, expedition.highestM));

  int get nights => expeditions.fold(0, (sum, expedition) => sum + expedition.nights);

  int get nightsOfFinished => finished.fold(0, (sum, expedition) => sum + expedition.nights);

  Set<TrekRegion> get regions => {for (final expedition in finished) ?expedition.trek?.region};

  Set<Ritu> get ritus => {for (final expedition in finished) Ritu.of(expedition.start.month)};

  Set<String> get spotted => {for (final log in logs) ...log.spotted};

  /// Different treks finished that go by a place of this [kind], no lower than
  /// [fromM].
  int treksWith(WaypointKind kind, {int fromM = 0}) => {
    for (final expedition in finished)
      if (expedition.trek?.waypoints.any((w) => w.kind == kind && w.altitudeM >= fromM) ?? false)
        expedition.trekId,
  }.length;

  List<Stamp> get stamps {
    final byTrek = <String, List<Expedition>>{};
    for (final expedition in finished) {
      byTrek.putIfAbsent(expedition.trekId, () => []).add(expedition);
    }
    return [
      for (final MapEntry(key: trekId, value: times) in byTrek.entries)
        Stamp(
          trekId: trekId,
          logId: times.first.stampedBy!.id,
          date: times.first.stampedBy!.startedAt,
          times: times.length,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
  }
}

class _Goal {
  const _Goal(this.id, this.title, this.detail, this.cap, this.target, this.of);

  final String id;
  final String title;
  final String detail;
  final MilestoneCap cap;
  final num target;

  /// How far along a walk is, in the same unit as [target].
  final num Function(_Walk) of;

  Milestone measure(_Walk walk) => Milestone(
    id: id,
    title: title,
    detail: detail,
    cap: cap,
    progress: (of(walk) / target).clamp(0, 1).toDouble(),
    unlockedAt: _unlockedAt(walk),
  );

  /// The date of the log that got them there.
  DateTime? _unlockedAt(_Walk walk) {
    for (var count = 1; count <= walk.logs.length; count++) {
      if (of(walk.upTo(count)) >= target) {
        return walk.logs[count - 1].startedAt;
      }
    }
    return null;
  }
}

const _highPassM = 3000;

_Goal _stone(int altitude, MilestoneCap cap) => _Goal(
  'alt-$altitude',
  '${metres(altitude)} stone',
  'Stand at ${metres(altitude)} or higher',
  cap,
  altitude,
  (walk) => walk.highestM,
);

_Goal _distance(int km, MilestoneCap cap) =>
    _Goal('km-$km', '$km km stone', 'Walk $km km in all', cap, km, (walk) => walk.km);

final _goals = [
  _stone(1000, MilestoneCap.orange),
  _stone(2000, MilestoneCap.yellow),
  _stone(3000, MilestoneCap.green),
  _stone(4000, MilestoneCap.blue),
  _stone(5000, MilestoneCap.black),
  _distance(25, MilestoneCap.orange),
  _distance(50, MilestoneCap.yellow),
  _distance(100, MilestoneCap.green),
  _distance(250, MilestoneCap.black),
  _Goal(
    'first-night',
    'First night out',
    'Finish a trek with a night in camp',
    MilestoneCap.orange,
    1,
    (walk) => walk.nightsOfFinished,
  ),
  _Goal(
    'ten-nights',
    'Ten nights out',
    'Spend ten nights in camp',
    MilestoneCap.blue,
    10,
    (walk) => walk.nights,
  ),
  _Goal(
    'three-regions',
    'Three regions',
    'Finish treks in three regions of India',
    MilestoneCap.yellow,
    3,
    (walk) => walk.regions.length,
  ),
  _Goal(
    'six-regions',
    'Six regions',
    'Finish treks in six regions of India',
    MilestoneCap.black,
    6,
    (walk) => walk.regions.length,
  ),
  _Goal(
    'six-ritus',
    'Six ritus',
    'Finish a trek in every Indian season',
    MilestoneCap.black,
    Ritu.values.length,
    (walk) => walk.ritus.length,
  ),
  _Goal(
    'monsoon-walker',
    'Monsoon walker',
    'Finish a trek in the rains, July or August',
    MilestoneCap.green,
    1,
    (walk) => walk.ritus.contains(Ritu.varsha) ? 1 : 0,
  ),
  _Goal(
    'fort-keeper',
    'Fort keeper',
    'Reach three different forts',
    MilestoneCap.yellow,
    3,
    (walk) => walk.treksWith(WaypointKind.fort),
  ),
  _Goal(
    'over-the-pass',
    'Over the pass',
    // Maps call the saddle below many a fort a pass too.
    'Cross a pass above ${metres(_highPassM)}',
    MilestoneCap.green,
    1,
    (walk) => walk.treksWith(WaypointKind.pass, fromM: _highPassM),
  ),
  _Goal(
    'three-lakes',
    'Lakeside',
    'Finish three treks that reach a lake',
    MilestoneCap.blue,
    3,
    (walk) => walk.treksWith(WaypointKind.lake),
  ),
  _Goal(
    'sharp-eyes',
    'Sharp eyes',
    'Spot ten different birds, animals or flowers',
    MilestoneCap.yellow,
    10,
    (walk) => walk.spotted.length,
  ),
];

/// A rung on the ladder from trailhead to summit.
class Level {
  const Level._({
    required this.index,
    required this.name,
    required this.xp,
    required this.from,
    required this.next,
  });

  factory Level.fromXp(int xp) {
    final safe = math.max(0, xp);
    final index = _ladder.lastIndexWhere((rung) => safe >= rung.$2);
    return Level._(
      index: index,
      name: _ladder[index].$1,
      xp: safe,
      from: _ladder[index].$2,
      next: index + 1 < _ladder.length ? _ladder[index + 1].$2 : null,
    );
  }

  static const _ladder = [
    ('Trailhead', 0),
    ('Forest line', 100),
    ('Meadow', 300),
    ('Base camp', 700),
    ('High camp', 1400),
    ('Ridge', 2500),
    ('Summit', 4000),
  ];

  /// 0 for Trailhead to 6 for Summit.
  final int index;
  final String name;
  final int xp;

  /// XP where this level starts.
  final int from;

  /// XP where the next one starts, null on the summit.
  final int? next;

  /// Share of this level done, 0 to 1. Always 1 on the summit.
  double get progress => next == null ? 1 : (xp - from) / (next! - from);
}

/// What earns XP. In one place so the numbers can be tuned against the ladder.
abstract final class Xp {
  static const booking = 40;
  static const post = 10;
  static const trailReport = 15;
  static const review = 20;
  static const trailReady = 60;
  static const lesson = 20;
  static const rightAnswer = 5;

  /// For getting to the top of a trek, or to the end of its route.
  static const finish = 50;

  /// What the way itself is worth. A simulated walk earns nothing.
  static int forLog(TrekLog log) => log.simulated ? 0 : _onFoot(log.distanceKm, log.ascentM);

  /// A weekend fort earns about 120, a Himalayan week about 400, however many
  /// logs it was written down in.
  static int forExpedition(Expedition expedition) =>
      _onFoot(expedition.km, expedition.ascentM) + (expedition.isDone ? finish : 0);

  static int _onFoot(double km, int ascentM) => (km * 5 + ascentM / 20).round();
}
