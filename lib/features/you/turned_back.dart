import 'dart:math' as math;

import '../../domain/domain.dart';

/// What someone walked who turned round at a place on the way: there and back.
typedef PartOfTrek = ({double distanceKm, int ascentM, int maxAltitudeM, Duration duration});

/// Works that out from the trek's own line, for a log written from memory. The
/// journal would otherwise count the whole trek for them.
PartOfTrek turnedBackAt(Trek trek, Waypoint place) {
  const step = .1;
  var up = 0.0, down = 0.0, top = trek.altitudeAt(0);
  var before = top;
  for (var km = step; km < place.km + step; km += step) {
    final here = trek.altitudeAt(math.min(km, place.km));
    here > before ? up += here - before : down += before - here;
    top = math.max(top, here);
    before = here;
  }
  final distance = math.min(place.km * 2, trek.distanceKm);
  return (
    distanceKm: distance,
    // Every descent on the way in is a climb on the way out.
    ascentM: (up + down).round(),
    maxAltitudeM: top.round(),
    duration: trek.hoursOnFoot * (distance / trek.distanceKm),
  );
}
