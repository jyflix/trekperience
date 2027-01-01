import '../../domain/domain.dart';
import '../weather/sun_times.dart';
import 'live_trek.dart';

/// Why somebody on a day trek has to turn round when they do.
enum TurnFor {
  /// To be back an hour before dark.
  dark,

  /// To be out before the gate or the forest closes.
  closing,

  /// The trek has an hour of its own for it.
  ownHour,
}

/// What is left of the day, set against what is left of the walk.
class Daylight {
  const Daylight({
    required this.sun,
    required this.left,
    required this.needed,
    required this.towards,
    this.turnBackBy,
    this.turnFor = TurnFor.dark,
    this.outBy,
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

    final outBy = trek.days == 1 ? _hourOn(time, trek.outBy) : null;
    DateTime? turnBackBy;
    var turnFor = TurnFor.dark;
    final top = _topKm(trek);
    if (trek.days == 1 && along < top) {
      // Going on makes the way back longer, so the last moment to turn is
      // sooner than the end of the day minus the way back.
      final back = trek.walkingTime(along, 0);
      DateTime turnFrom(DateTime end) => time.add((end.difference(time) - back) * .5);
      // An hour is kept in hand before dark.
      turnBackBy = turnFrom(sun.sunset.subtract(const Duration(hours: 1)));
      for (final (hour, reason) in [
        if (outBy != null) (turnFrom(outBy), TurnFor.closing),
        if (_hourOn(time, trek.turnBackBy) case final own?) (own, TurnFor.ownHour),
      ]) {
        if (hour.isAfter(turnBackBy!)) continue;
        turnBackBy = hour;
        turnFor = reason;
      }
    }
    return Daylight(
      sun: sun,
      left: left,
      needed: needed,
      towards: shelter,
      turnBackBy: turnBackBy,
      turnFor: turnFor,
      outBy: outBy,
    );
  }

  final SunTimes sun;

  /// Until sunset. Zero after dark.
  final Duration left;

  /// To [towards], at the pace the itinerary expects.
  final Duration needed;

  /// The next camp or village, or the end of the route. Null once there.
  final Waypoint? towards;

  /// On a day trek, while still going up: turn round by then, wherever you
  /// are. The soonest of the hours in [TurnFor]; [turnFor] says which. In the
  /// past when it is already late.
  final DateTime? turnBackBy;
  final TurnFor turnFor;

  /// On a day trek with a gate or a forest that closes: when everybody has to
  /// be out.
  final DateTime? outBy;

  /// Negative when dark comes first.
  Duration get spare => left - needed;

  bool get isDark => left == Duration.zero;

  /// "13:00" on the day of [time].
  static DateTime? _hourOn(DateTime time, String? hour) {
    final parts = hour?.split(':').map(int.tryParse).toList();
    return switch (parts) {
      [final h?, final m?] => DateTime(time.year, time.month, time.day, h, m),
      _ => null,
    };
  }

  static double _topKm(Trek trek) {
    var top = trek.waypoints.first;
    for (final waypoint in trek.waypoints) {
      if (waypoint.altitudeM > top.altitudeM) top = waypoint;
    }
    return top.km;
  }
}
