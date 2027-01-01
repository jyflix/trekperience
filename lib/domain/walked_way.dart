import 'dart:math' as math;

import 'models/journal.dart';
import 'models/trek.dart';

/// Where on the route of its trek a recorded walk went. A trace counts from
/// its own first step, which may have been at the third camp.
class WalkedWay {
  factory WalkedWay(TrekLog log, Trek trek) {
    final trace = log.trace;
    final last = trace.isEmpty ? 0.0 : trace.last.km;
    final left = trek.routeKm - log.startKm;
    // A phone never measures quite what the guidebook says. Somebody who came
    // to the end of the route walked all of it, whatever the phone made of it.
    // The height tells them from somebody who stopped at a camp just before.
    double offBy(double km) => (trace.last.altitudeM - trek.altitudeAt(km)).abs();
    final isToTheEnd =
        log.finished &&
        last > 0 &&
        (left - last).abs() < left * .2 &&
        offBy(trek.routeKm) < offBy(log.startKm + last) + 40;
    var until = last;
    if (!log.finished && trace.isNotEmpty) {
      // They turned round at the highest place, and went back past places that
      // have their name already.
      final top = trace.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a);
      if (top.km > .3) until = top.km;
    }
    return WalkedWay._(trek, log.startKm, isToTheEnd ? left / last : 1, until);
  }

  const WalkedWay._(this._trek, this._from, this._stretch, this._until);

  final Trek _trek;
  final double _from, _stretch, _until;

  /// Kilometres from the trailhead at [km] of the trace.
  double alongAt(double km) => math.min(_from + math.min(km, _until) * _stretch, _trek.routeKm);

  /// The places they passed, and where on the trace each of them is.
  Iterable<({Waypoint place, double km})> get places sync* {
    final end = alongAt(_until);
    for (final place in _trek.waypoints) {
      if (place.km < _from - .05 || place.km > end + .05) continue;
      yield (place: place, km: math.max(0, (place.km - _from) / _stretch));
    }
  }

  /// The last of [places] they had passed at [km] of the trace.
  Waypoint? placeAt(double km) {
    final along = alongAt(km);
    Waypoint? last;
    for (final (:place, km: _) in places) {
      if (place.km > along + .02) break;
      last = place;
    }
    return last;
  }
}
