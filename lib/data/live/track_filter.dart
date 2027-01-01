import 'dart:math' as math;

import 'position_source.dart';

/// Turns raw positions into a distance and a climb worth believing.
///
/// A phone lying still on a rock wanders several metres a minute, and its
/// height by more. Added up, that would be kilometres by evening. So positions
/// are taken as the middle of the last few, a step only counts when it is
/// longer than the doubt about it, and a climb when it is more than the
/// height's own trembling.
class TrackFilter {
  TrackFilter({this.km = 0, this.ascentM = 0});

  /// Positions vaguer than this are ignored, in metres.
  static const worstAccuracy = 50.0;

  /// Faster than anyone walks, in metres a second: a jump or a jeep.
  static const _tooFast = 4.2;
  static const _climbStep = 8.0;
  static const _window = 5;

  double km;
  double ascentM;

  /// Smoothed height above the sea, once the phone has given one.
  double? altitudeM;

  /// Over the last half minute.
  double speedKmh = 0;

  Fix? _last;
  Fix? _stood;

  /// The height the last counted climb ended at. Null before the first height,
  /// and again after every break.
  double? _climbedFrom;
  final _places = <Fix>[];
  final _heights = <double>[];
  final _lately = <({DateTime at, double km})>[];

  /// The last position that was good enough to use.
  Fix? get last => _last;

  /// Takes the next position. True when it moved the walker along.
  bool add(Fix fix) {
    final last = _last;
    if (fix.accuracyM > worstAccuracy || (last != null && !fix.at.isAfter(last.at))) return false;
    _last = fix;
    if (fix.altitudeM case final height?) {
      _push(_heights, height);
      _climb(_middle(_heights));
    }

    _push(_places, fix);
    final here = Fix(
      lat: _middle([for (final place in _places) place.lat]),
      lng: _middle([for (final place in _places) place.lng]),
      accuracyM: fix.accuracyM,
      at: fix.at,
    );
    final stood = _stood;
    if (stood == null) {
      _stood = here;
      _measureSpeed(fix.at);
      return true;
    }
    final metres = metresBetween(stood.lat, stood.lng, here.lat, here.lng);
    final hasMoved = metres >= math.max(8, fix.accuracyM * .6);
    var counts = false;
    if (hasMoved) {
      _stood = here;
      final seconds = here.at.difference(stood.at).inMilliseconds / 1000;
      counts = metres / seconds <= _tooFast;
      if (counts) km += metres / 1000;
    }
    _measureSpeed(fix.at);
    return counts;
  }

  /// Forgets where it was and how high, so that a drive during a pause is
  /// neither walked nor climbed.
  void breakOff() {
    _stood = null;
    _climbedFrom = null;
    _places.clear();
    _heights.clear();
    _lately.clear();
    speedKmh = 0;
  }

  void _measureSpeed(DateTime at) {
    _lately.add((at: at, km: km));
    while (_lately.length > 2 && at.difference(_lately.first.at) > const Duration(seconds: 30)) {
      _lately.removeAt(0);
    }
    final seconds = at.difference(_lately.first.at).inSeconds;
    if (seconds >= 8) speedKmh = (km - _lately.first.km) * 3600 / seconds;
  }

  void _climb(double middle) {
    final smooth = altitudeM = _climbedFrom == null ? middle : altitudeM! * .7 + middle * .3;
    final from = _climbedFrom ??= smooth;
    if ((smooth - from).abs() < _climbStep) return;
    if (smooth > from) ascentM += smooth - from;
    _climbedFrom = smooth;
  }

  static void _push<T>(List<T> window, T value) {
    window.add(value);
    if (window.length > _window) window.removeAt(0);
  }

  static double _middle(List<double> values) => ([...values]..sort())[values.length ~/ 2];
}

/// Distance over the ground (haversine).
double metresBetween(double latA, double lngA, double latB, double lngB) {
  const earth = 6371008.8, rad = math.pi / 180;
  final dLat = (latB - latA) * rad, dLng = (lngB - lngA) * rad;
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(latA * rad) * math.cos(latB * rad) * math.pow(math.sin(dLng / 2), 2);
  return 2 * earth * math.asin(math.sqrt(math.min(1, h)));
}
