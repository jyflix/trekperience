import '../../domain/domain.dart';
import '../../domain/walking_time.dart';
import '../weather/sun_times.dart';
import 'live_trek.dart';

/// What is left of the day, set against what is left of the walk.
class Daylight {
  const Daylight({
    required this.sun,
    required this.left,
    required this.needed,
    required this.towards,
    this.turnBackBy,
  });

  /// For someone at [live] on [trek] at [now]. On a simulated walk the hour is
  /// the walk's own.
  factory Daylight.of(LiveTrek live, Trek trek, DateTime now) {
    final hour = live.hour;
    final time = hour == null
        ? now
        : DateTime(now.year, now.month, now.day, hour.floor(), (hour % 1 * 60).floor());
    final sun = SunTimes.at(trek.high.lat, trek.high.lng, time);
    final left = time.isBefore(sun.sunset) ? sun.sunset.difference(time) : Duration.zero;
    final along = live.alongOf(trek);

    // Aim for the next place to sleep, or the end of the route.
    final shelter = trek.waypoints
        .where(
          (w) =>
              w.km > along + .05 &&
              (w.kind == WaypointKind.camp ||
                  w.kind == WaypointKind.village ||
                  w == trek.waypoints.last),
        )
        .firstOrNull;
    final needed = shelter == null ? Duration.zero : trek.walkingTime(along, shelter.km);

    DateTime? turnBackBy;
    final top = _topKm(trek);
    if (trek.days == 1 && along < top) {
      // Going on makes the way back longer, so the last moment to turn is
      // sooner than sunset minus the way back. An hour is kept in hand.
      final back = trek.walkingTime(along, 0);
      final slack = sun.sunset.difference(time) - back - const Duration(hours: 1);
      turnBackBy = time.add(slack * .5);
    }
    return Daylight(sun: sun, left: left, needed: needed, towards: shelter, turnBackBy: turnBackBy);
  }

  final SunTimes sun;

  /// Until sunset. Zero after dark.
  final Duration left;

  /// To [towards], at the pace the itinerary expects.
  final Duration needed;

  /// The next camp or village, or the end of the route. Null once there.
  final Waypoint? towards;

  /// On a day trek, while still going up: turn round by then, wherever you
  /// are, to be back an hour before dark. In the past when it is already late.
  final DateTime? turnBackBy;

  /// Negative when dark comes first.
  Duration get spare => left - needed;

  bool get isDark => left == Duration.zero;

  static double _topKm(Trek trek) {
    var top = trek.waypoints.first;
    for (final waypoint in trek.waypoints) {
      if (waypoint.altitudeM > top.altitudeM) top = waypoint;
    }
    return top.km;
  }
}
