import 'dart:math' as math;

import 'models/trek.dart';

/// How long a stretch of a trek takes on foot.
///
/// Naismith's rule, an hour for every 5 km and another for every 600 m
/// climbed, then stretched so that the whole route takes the hours its
/// itinerary says. That way the thin air, the snow and the tea stops of each
/// trek are already in it.
extension WalkingTime on Trek {
  /// From [fromKm] to [toKm] along the route; walking back when [toKm] is the
  /// smaller.
  Duration walkingTime(double fromKm, double toKm) =>
      Duration(seconds: (_naismithHours(fromKm, toKm) * _pace * 3600).round());

  /// The hours on foot of the whole itinerary.
  Duration get hoursOnFoot => Duration(minutes: (_hoursTold * 60).round());

  /// A day without a kilometre is spent in a jeep or a camp.
  double get _hoursTold => itinerary.fold(0, (sum, day) => day.km > 0 ? sum + day.hours : sum);

  double get _pace {
    final told = _hoursTold;
    final walked = _naismithHours(0, routeKm) * (routeKm <= 0 ? 1 : distanceKm / routeKm);
    if (told <= 0 || walked <= 0) return 1.25;
    // A day of 1.5 km to a temple, with all its steps, comes to 3.6.
    return (told / walked).clamp(.8, 4);
  }

  double _naismithHours(double fromKm, double toKm) {
    final a = fromKm.clamp(0.0, routeKm), b = toKm.clamp(0.0, routeKm);
    final km = (b - a).abs();
    if (km == 0) return 0;
    final steps = math.max(1, (km / .25).ceil());
    var climbed = 0.0;
    var height = altitudeAt(a);
    for (var i = 1; i <= steps; i++) {
      final next = altitudeAt(a + (b - a) * i / steps);
      if (next > height) climbed += next - height;
      height = next;
    }
    return km / 5 + climbed / 600;
  }
}
