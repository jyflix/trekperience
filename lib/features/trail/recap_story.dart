import '../../data/live/simulated_walk.dart';
import '../../domain/domain.dart';
import 'climb_line.dart';
import 'trail_plan.dart' show placeName;

/// The moments of a recap, in the order they are told.
enum Moment {
  /// Setting out, in the light of that hour.
  start(Duration(milliseconds: 5200)),

  /// The climb as a line of light.
  climb(Duration(milliseconds: 7600)),

  /// Their height among the other high places.
  height(Duration(milliseconds: 6800)),

  /// What they saw on the way.
  spotted(Duration(milliseconds: 5600)),

  /// The seal comes down, or the wise way home.
  end(Duration(milliseconds: 6400)),

  /// A picture to keep or to send.
  card(Duration(milliseconds: 1400));

  const Moment(this.lasts);

  final Duration lasts;
}

/// Another trek, and how high it goes.
typedef Peak = ({String name, int altitudeM});

/// What there is to tell about one walk. Everything in it is counted from the
/// log or looked up in the catalogue.
class RecapStory {
  RecapStory._({
    required this.log,
    required this.trek,
    required this.climb,
    required this.below,
    required this.others,
    required this.above,
    required this.earned,
    required this.expedition,
  });

  factory RecapStory.of({
    required TrekLog log,
    required Trek? trek,
    required Iterable<Trek> treks,
    required Passport passport,
  }) {
    final mine = log.maxAltitudeM;
    final peaks = [
      for (final other in treks)
        if (other.id != log.trekId && !other.isClosed)
          (name: other.name, altitudeM: other.high.altitudeM),
    ]..sort((a, b) => a.altitudeM.compareTo(b.altitudeM));
    final below = [
      for (final peak in peaks)
        if (peak.altitudeM < mine) peak,
    ];
    final above = [
      for (final peak in peaks)
        if (peak.altitudeM > mine) peak,
    ];
    return RecapStory._(
      log: log,
      trek: trek,
      climb: ClimbLine.of(log, trek),
      // A ladder up to them: the closest, and two on the way there.
      below: {
        if (below.isNotEmpty) ...[
          below[below.length ~/ 3],
          below[below.length * 2 ~/ 3],
          below.last,
        ],
      }.toList(),
      others: peaks.length,
      above: above.firstOrNull,
      earned: [
        // A simulated walk earns nothing.
        if (!log.simulated)
          for (final milestone in passport.milestones)
            if (milestone.unlockedAt == log.startedAt) milestone,
      ],
      expedition: passport.expeditionOf(log.id),
    );
  }

  final TrekLog log;

  /// Null when an organiser has taken it away since.
  final Trek? trek;
  final ClimbLine climb;

  /// Up to three that stay lower, lowest first.
  final List<Peak> below;

  /// How many there are to measure against.
  final int others;

  /// The next one up.
  final Peak? above;

  /// Milestones this walk brought.
  final List<Milestone> earned;

  /// The trek that this walk is all of, or one day of. Null for a simulated
  /// walk.
  final Expedition? expedition;

  /// When they earned the stamp of this trek. Null as long as they have not
  /// stood at the top, and after a walk on the sofa.
  DateTime? get stampedOn => expedition?.stampedBy?.startedAt;

  String get name => trek?.name ?? 'A trek that is gone';

  /// The hour of the day they set out. A simulated walk always sets out in the
  /// morning, whenever it was switched on.
  double get startHour =>
      log.simulated ? SimulatedWalk.setsOutAt : log.startedAt.hour + log.startedAt.minute / 60;

  /// Where they set out, when it was not at the trailhead.
  String? get startPlace => log.startKm < .3 ? null : _nameOf(_way?.placeAt(0));

  static String? _nameOf(Waypoint? place) => place == null ? null : placeName(place);

  late final List<Moment> moments = [
    Moment.start,
    Moment.climb,
    if (log.maxAltitudeM > 0 && others > 0) Moment.height,
    if (log.spotted.isNotEmpty) Moment.spotted,
    Moment.end,
    Moment.card,
  ];

  late final WalkedWay? _way = trek == null ? null : WalkedWay(log, trek!);

  /// The last place passed [km] after the line begins, for the light to name as
  /// it goes by.
  String? placeAt(double km) {
    final trek = this.trek;
    if (trek == null) return null;
    if (log.trace.length > 1) return _nameOf(_way?.placeAt(log.trace.first.km + km));
    // The line is that of the route then.
    return _nameOf(trek.waypoints.where((place) => place.km <= km + .02).lastOrNull);
  }
}
