import '../../domain/domain.dart';
import 'climb_line.dart';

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

  String get name => trek?.name ?? 'A trek that is gone';

  double get startHour => log.startedAt.hour + log.startedAt.minute / 60;

  late final List<Moment> moments = [
    Moment.start,
    Moment.climb,
    if (log.maxAltitudeM > 0 && others > 0) Moment.height,
    if (log.spotted.isNotEmpty) Moment.spotted,
    Moment.end,
    Moment.card,
  ];

  /// The last place passed [km] after the line begins, for the light to name as it goes by.
  String? placeAt(double km) {
    final trek = this.trek;
    if (trek == null) return null;
    final from = log.trace.length > 1 ? log.trace.first.km : 0.0;
    String? name;
    for (final place in trek.waypoints) {
      if (place.km <= from + km + .02) name = place.name;
    }
    return name;
  }
}
