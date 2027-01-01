import 'bodies.dart';
import 'sights.dart';
import 'sky_moment.dart';
import 'star_map.dart';
import 'turn.dart';

/// A sight, and where it stands.
typedef Seen = ({Sight sight, Way way});

/// A sight that is still to come, and when.
typedef Coming = ({Sight sight, Way way, DateTime at});

/// Where things are in the sky and which of them can be seen.
class SkyGuide {
  const SkyGuide(this.map);

  final StarMap map;

  /// Under this, in degrees, a ridge or the haze hides most things.
  static const clearOfRidge = 7.0;

  /// The middle of [sight]: east, north, up. For the Milky Way, its best part
  /// that is up.
  Way wayTo(Sight sight, SkyMoment sky) {
    if (sight.id == Sights.moon.id) return sky.moon;
    if (sight.planet case final planet?) return sky.planet(planet);
    if (sight.id == Sights.milkyWay.id) {
      // From the brightest stretch, in Sagittarius, to the faintest.
      Way? best;
      for (final longitude in const [2.0, 30.0, 78.0, 290.0, 120.0, 200.0]) {
        final way = sky.stars(StarMap.galactic(longitude));
        if (degrees(way.altitude) > 22) return way;
        if (best == null || way.altitude > best.altitude) best = way;
      }
      return best!;
    }
    var sum = (x: 0.0, y: 0.0, z: 0.0);
    for (final star in sight.all) {
      sum += map.way(star);
    }
    return sky.stars(sum).unit;
  }

  bool canSee(Sight sight, Way way, SkyMoment sky) {
    if (degrees(way.altitude) < clearOfRidge) return false;
    final needs = switch (sight.planet) {
      final planet? => planetMagnitude(planet, sky.days) + .8,
      null when sight.id == Sights.moon.id => sky.lit < .01 ? 99.0 : -4.0,
      null => sight.needs,
    };
    return needs <= sky.faintest;
  }

  /// What can be seen now if there are no clouds, the best first.
  List<Seen> up(SkyMoment sky) {
    final found = <(double, Seen)>[
      for (final sight in Sights.all)
        if (sight.listed)
          if (wayTo(sight, sky) case final way when canSee(sight, way, sky))
            (_worth(sight, way, sky), (sight: sight, way: way)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, seen) in found) seen];
  }

  /// What is not to be seen at [sky] but will be later in [night], soonest
  /// first.
  List<Coming> later(SkyMoment sky, SkyNight night) {
    final waiting = {
      for (final sight in Sights.all)
        if (sight.listed && !canSee(sight, wayTo(sight, sky), sky)) sight,
    };
    final coming = <Coming>[];
    var clock = sky.clock;
    while (waiting.isNotEmpty) {
      clock = clock.add(const Duration(minutes: 10));
      if (clock.isAfter(night.sunrise)) break;
      final then = SkyMoment(sky.camp, clock);
      for (final sight in waiting.toList()) {
        final way = wayTo(sight, then);
        if (canSee(sight, way, then)) {
          waiting.remove(sight);
          coming.add((
            sight: sight,
            way: way,
            at: DateTime(clock.year, clock.month, clock.day, clock.hour, clock.minute ~/ 10 * 10),
          ));
        }
      }
    }
    return coming;
  }

  static double _worth(Sight sight, Way way, SkyMoment sky) {
    final height = degrees(way.altitude);
    final brightness = switch (sight.planet) {
      final planet? => -planetMagnitude(planet, sky.days) * .4,
      null when sight.id == Sights.moon.id => sky.lit,
      // The bright stretch beside the scorpion's tail is the best of the sky,
      // the thin one of winter is easily missed.
      null when sight.id == Sights.milkyWay.id =>
        degrees(sky.stars(StarMap.galactic(2)).altitude) > 15 ? 1.2 : -1.5,
      null => 0.0,
    };
    return sight.worth + brightness - (height < 20 ? (20 - height) * .12 : 0);
  }

  /// One sentence on the Moon and the dark. [night] tells when it goes.
  String moonWords(SkyMoment sky, SkyNight night, String Function(DateTime) time) {
    final percent = (sky.lit * 100).round();
    if (!sky.moonIsUp) {
      final rise = _moonChange(sky, night, up: true);
      return switch (rise) {
        null => 'The Moon is down for the rest of the night. Good for the faint stars.',
        final at when sky.lit < .3 => 'The Moon is down until ${time(at)}, and then it is thin.',
        final at =>
          'The Moon is down until ${time(at)}. Look for the faint stars before it comes up.',
      };
    }
    final set = _moonChange(sky, night, up: false);
    final until = set == null ? 'for the rest of the night' : 'until ${time(set)}';
    if (sky.lit < .3) return 'The Moon is up $until, $percent per cent lit: too thin to disturb.';
    if (sky.lit < .6) {
      return 'The Moon is up $until, $percent per cent lit. It takes the faintest stars away.';
    }
    return 'The Moon is up $until, $percent per cent lit. It is bright enough to drown the '
        'fainter stars and most of Akash Ganga.';
  }

  /// When the Moon next comes over the horizon, or goes under it.
  DateTime? _moonChange(SkyMoment sky, SkyNight night, {required bool up}) {
    var clock = sky.clock;
    while (clock.isBefore(night.sunrise)) {
      clock = clock.add(const Duration(minutes: 5));
      if (SkyMoment(sky.camp, clock).moonIsUp == up) {
        return DateTime(clock.year, clock.month, clock.day, clock.hour, clock.minute ~/ 5 * 5);
      }
    }
    return null;
  }
}
