import 'dart:math' as math;

import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/ui/elevation_profile.dart' show ProfilePoint;
import '../../domain/domain.dart';

/// The height line of one walk: the recorded one when there is one, otherwise
/// the line of the trek itself as far as they got.
class WalkLine {
  const WalkLine._(this.points, {required this.isRecorded});

  factory WalkLine.of(TrekLog log, Trek? trek) {
    if (log.trace.length > 1) return WalkLine._(_recorded(log, trek), isRecorded: true);
    if (trek == null || trek.routeKm <= 0) {
      final high = log.maxAltitudeM.toDouble();
      return WalkLine._([
        (km: 0, altitudeM: high, name: null),
        (km: math.max(.1, log.distanceKm), altitudeM: high, name: null),
      ], isRecorded: false);
    }
    return WalkLine._(_fromRoute(log, trek), isRecorded: false);
  }

  /// In walking order. Waypoints carry their name.
  final List<ProfilePoint> points;
  final bool isRecorded;

  double get km => points.last.km;

  /// Height at [share] of the way, 0 to 1.
  double altitudeAt(double share) {
    final km = clamp01(share) * this.km;
    var i = 1;
    while (i < points.length - 1 && points[i].km < km) {
      i++;
    }
    final a = points[i - 1], b = points[i];
    final span = b.km - a.km;
    return span <= 0 ? b.altitudeM : lerp(a.altitudeM, b.altitudeM, clamp01((km - a.km) / span));
  }

  /// How much of all the climbing is behind them at [share] of the way.
  double climbedShare(double share) {
    final until = clamp01(share) * km;
    var behind = 0.0, all = 0.0;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final gain = b.altitudeM - a.altitudeM;
      if (gain <= 0) continue;
      all += gain;
      if (b.km <= until) {
        behind += gain;
      } else if (a.km < until) {
        behind += gain * (until - a.km) / (b.km - a.km);
      }
    }
    return all == 0 ? clamp01(share) : behind / all;
  }

  static List<ProfilePoint> _recorded(TrekLog log, Trek? trek) {
    final points = <ProfilePoint>[
      for (final point in log.trace)
        // The smoothed high point is the one the log goes by.
        (
          km: point.km,
          altitudeM: math.min(point.altitudeM, log.maxAltitudeM).toDouble(),
          name: null,
        ),
    ];
    if (trek == null || trek.routeKm <= 0) return points;
    // A phone never measures quite what the guidebook says, so names go where
    // they belong along the recorded distance.
    final reach = _reachOf(log, trek);
    final stretch = points.last.km / reach;
    for (final waypoint in trek.waypoints) {
      if (waypoint.km > reach + .05) break;
      final at = waypoint.km * stretch;
      var nearest = 0;
      for (var i = 1; i < points.length; i++) {
        if ((points[i].km - at).abs() < (points[nearest].km - at).abs()) nearest = i;
      }
      final point = points[nearest];
      points[nearest] = (km: point.km, altitudeM: point.altitudeM, name: waypoint.name);
    }
    return points;
  }

  static List<ProfilePoint> _fromRoute(TrekLog log, Trek trek) {
    final reach = _reachOf(log, trek);
    final names = {
      for (final waypoint in trek.waypoints)
        if (waypoint.km <= reach + .05) waypoint.km: waypoint.name,
    };
    const steps = 72;
    final out = <ProfilePoint>[
      for (final km in {
        for (var i = 0; i <= steps; i++) reach * i / steps,
        ...names.keys,
      }.toList()..sort())
        (km: km, altitudeM: trek.altitudeAt(km), name: names[km]),
    ];
    // Some routes stop at the high point, though everyone walked back down.
    final goesBack = log.distanceKm > reach * 1.6 && out.last.altitudeM - out.first.altitudeM > 100;
    if (!goesBack) return out;
    return [
      ...out,
      for (final point in out.reversed.skip(1))
        (km: reach * 2 - point.km, altitudeM: point.altitudeM, name: null),
    ];
  }

  /// How far along the route they got. Someone who turned back did so at the
  /// highest place in their log.
  static double _reachOf(TrekLog log, Trek trek) {
    if (log.finished) return trek.routeKm;
    const steps = 240;
    for (var i = 1; i <= steps; i++) {
      final km = trek.routeKm * i / steps;
      if (trek.altitudeAt(km) >= log.maxAltitudeM) return km;
    }
    return trek.routeKm;
  }
}
