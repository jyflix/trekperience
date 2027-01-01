import 'dart:math' as math;

/// The sun at one place on one day.
///
/// Times are on India's clock (UTC+5:30), which the app uses for every time of
/// day. They are for a flat horizon: a ridge hides the sun sooner.
class SunTimes {
  const SunTimes({
    required this.sunrise,
    required this.sunset,
    required this.sunriseAzimuth,
    required this.sunsetAzimuth,
  });

  /// NOAA's solar equations, good to about a minute at India's latitudes.
  factory SunTimes.at(double lat, double lng, DateTime date) {
    final phi = _rad(lat);
    final midnight = DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch;

    // Minutes after midnight, and the direction. The sun moves a little
    // between noon and the horizon, so the first answer is fed back once.
    (double, double) crossing(int side) {
      var minutes = 720.0;
      var azimuth = 0.0;
      for (var i = 0; i < 2; i++) {
        final utc = midnight + (minutes - _zone) * 60000;
        final (:declination, :equationOfTime) = _sun(utc / 86400000 + 2440587.5);
        final hourAngle = math.acos(
          (math.cos(_rad(_zenith)) / (math.cos(phi) * math.cos(declination)) -
                  math.tan(phi) * math.tan(declination))
              .clamp(-1.0, 1.0),
        );
        minutes = 720 - 4 * lng - equationOfTime + _zone + side * 4 * _deg(hourAngle);
        final fromNorth = math.acos(
          ((math.sin(declination) - math.sin(phi) * math.cos(_rad(_zenith))) /
                  (math.cos(phi) * math.sin(_rad(_zenith))))
              .clamp(-1.0, 1.0),
        );
        azimuth = side < 0 ? _deg(fromNorth) : 360 - _deg(fromNorth);
      }
      return (minutes, azimuth);
    }

    DateTime clock(double minutes) =>
        DateTime(date.year, date.month, date.day, 0, 0, (minutes * 60).round());

    final (up, upAzimuth) = crossing(-1);
    final (down, downAzimuth) = crossing(1);
    return SunTimes(
      sunrise: clock(up),
      sunset: clock(down),
      sunriseAzimuth: upAzimuth,
      sunsetAzimuth: downAzimuth,
    );
  }

  /// India's clock, in minutes ahead of UTC.
  static const _zone = 330.0;

  /// Just past the horizon: half the sun's width, plus the bending of light.
  static const _zenith = 90.833;

  final DateTime sunrise;
  final DateTime sunset;

  /// Where on the horizon, in degrees clockwise from true north.
  final double sunriseAzimuth;
  final double sunsetAzimuth;

  Duration get daylight => sunset.difference(sunrise);

  bool isUpAt(DateTime time) => !time.isBefore(sunrise) && time.isBefore(sunset);
}

({double declination, double equationOfTime}) _sun(double julianDay) {
  final c = (julianDay - 2451545) / 36525;
  final longitude = _rad((280.46646 + c * (36000.76983 + c * .0003032)) % 360);
  final anomaly = _rad(357.52911 + c * (35999.05029 - c * .0001537));
  final e = .016708634 - c * (.000042037 + c * .0000001267);
  final centre = _rad(
    math.sin(anomaly) * (1.914602 - c * (.004817 + c * .000014)) +
        math.sin(2 * anomaly) * (.019993 - c * .000101) +
        math.sin(3 * anomaly) * .000289,
  );
  final node = _rad(125.04 - 1934.136 * c);
  final apparent = longitude + centre - _rad(.00569 + .00478 * math.sin(node));
  final tilt = _rad(
    23 +
        (26 + (21.448 - c * (46.815 + c * (.00059 - c * .001813))) / 60) / 60 +
        .00256 * math.cos(node),
  );
  final y = math.pow(math.tan(tilt / 2), 2).toDouble();
  return (
    declination: math.asin(math.sin(tilt) * math.sin(apparent)),
    equationOfTime:
        4 *
        _deg(
          y * math.sin(2 * longitude) -
              2 * e * math.sin(anomaly) +
              4 * e * y * math.sin(anomaly) * math.cos(2 * longitude) -
              .5 * y * y * math.sin(4 * longitude) -
              1.25 * e * e * math.sin(2 * anomaly),
        ),
  );
}

/// Where the moon is in its month: 0 new, .25 half and growing, .5 full, .75
/// half and shrinking. Right to within an hour or so.
double moonPhaseAt(DateTime time) {
  final day = time.toUtc().millisecondsSinceEpoch / 86400000 + 2440587.5;
  final c = (day - 2451545) / 36525;
  final elongation = 297.8501921 + 445267.1114034 * c;
  final d = _rad(elongation);
  final sun = _rad(357.5291092 + 35999.0502909 * c);
  final moon = _rad(134.9633964 + 477198.8675055 * c);
  final node = _rad(93.2720950 + 483202.0175233 * c);
  final moonAhead =
      6.288774 * math.sin(moon) +
      1.274027 * math.sin(2 * d - moon) +
      .658314 * math.sin(2 * d) +
      .213618 * math.sin(2 * moon) -
      .185116 * math.sin(sun) -
      .114332 * math.sin(2 * node) +
      .058793 * math.sin(2 * d - 2 * moon) +
      .057066 * math.sin(2 * d - sun - moon) +
      .053322 * math.sin(2 * d + moon) +
      .045758 * math.sin(2 * d - sun) -
      .040923 * math.sin(sun - moon) -
      .034720 * math.sin(d) -
      .030383 * math.sin(sun + moon);
  final sunAhead =
      1.914602 * math.sin(sun) + .019993 * math.sin(2 * sun) + .000289 * math.sin(3 * sun);
  return ((elongation + moonAhead - sunAhead) % 360) / 360;
}

/// The eight shapes of the moon, in plain words.
enum MoonShape {
  newMoon('New moon'),
  young('Young moon'),
  halfGrowing('Half moon, growing'),
  nearlyFull('Nearly full'),
  full('Full moon'),
  justPastFull('Just past full'),
  halfShrinking('Half moon, shrinking'),
  old('Old moon');

  const MoonShape(this.label);

  final String label;

  static MoonShape of(double phase) => values[((phase % 1) * 8).round() % 8];
}

/// How much of the moon's face is lit, 0 to 1. Under a quarter makes a good
/// night for stars.
double moonlight(double phase) => (1 - math.cos(phase * 2 * math.pi)) / 2;

double _rad(double degrees) => degrees * math.pi / 180;

double _deg(double radians) => radians * 180 / math.pi;
