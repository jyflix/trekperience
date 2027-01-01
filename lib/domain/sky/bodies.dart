import 'dart:math' as math;

import 'turn.dart';

/// India's clock ahead of the world's, in days.
const _indiaAhead = 5.5 / 24;

/// Days since noon on 1 January 2000, world time, from a time on India's clock.
///
/// The app keeps wall-clock times that read as India's whatever zone the phone
/// is set to, so only the figures on the clock count here.
double skyDays(DateTime clock) =>
    DateTime.utc(
          clock.year,
          clock.month,
          clock.day,
          clock.hour,
          clock.minute,
          clock.second,
          clock.millisecond,
        ).millisecondsSinceEpoch /
        86400000 -
    10957.5 -
    _indiaAhead;

/// The five planets that can be seen without a telescope.
enum Planet { mercury, venus, mars, jupiter, saturn }

/// From the sky's map of the year 2000, which star lists use, to that of the
/// day. The pole wanders in a circle that takes 26,000 years.
Turn precession(double days) {
  final t = days / 36525;
  double arc(double a, double b) => radians((a + b * t) * t / 3600);
  return Turn.aboutZ(-arc(2306.2181, 1.09468))
      .after(Turn.aboutY(arc(2004.3109, -.42665)))
      .after(Turn.aboutZ(-arc(2306.2181, .30188)));
}

/// From the sky's map of the day to a camp: east, north and up.
Turn horizonAt(double days, {required double lat, required double lng}) {
  final t = days / 36525;
  final sidereal = 280.46061837 + 360.98564736629 * days + .000387933 * t * t;
  final here = radians(sidereal + lng);
  final phi = radians(lat);
  final s = math.sin(here), c = math.cos(here);
  return Turn(
    (x: -s, y: c, z: 0),
    (x: -math.sin(phi) * c, y: -math.sin(phi) * s, z: math.cos(phi)),
    (x: math.cos(phi) * c, y: math.cos(phi) * s, z: math.sin(phi)),
  );
}

double _tilt(double days) => radians(23.4392911 - .0130042 * days / 36525);

/// From the plane the planets move in to the sky's map.
Turn _offEcliptic(double days) => Turn.aboutX(-_tilt(days));

/// The Sun on the map of the year 2000, its distance in the length of the
/// vector, in earth orbits.
Way sunAt(double days) => _offEcliptic(0)(_orbit(_earth, days) * -1);

/// A planet on the map of the year 2000, as seen from here, its distance in
/// the length of the vector. Good to a few hundredths of a degree until 2050.
Way planetAt(Planet planet, double days) {
  final earth = _orbit(_earth, days);
  final elements = _planets[planet]!;
  var way = _orbit(elements, days) - earth;
  // Light needs up to an hour and a half from Saturn: see it where it was.
  way = _orbit(elements, days - way.length * .0057755) - earth;
  return _offEcliptic(0)(way);
}

/// How bright a planet looks. Smaller is brighter: Venus reaches -4.5, the
/// faintest star a good eye sees is 6.
double planetMagnitude(Planet planet, double days) {
  final sun = sunAt(days);
  final here = planetAt(planet, days);
  final fromSun = (here - sun).length;
  final far = here.length;
  final phase = degrees(
    math.acos(
      ((fromSun * fromSun + far * far - sun.length * sun.length) / (2 * fromSun * far)).clamp(
        -1.0,
        1.0,
      ),
    ),
  );
  final distance = 5 * math.log(fromSun * far) / math.ln10;
  // Meeus, Astronomical Algorithms, chapter 41, without Saturn's rings.
  return distance +
      switch (planet) {
        Planet.mercury =>
          -.42 + .0380 * phase - .000273 * phase * phase + 2e-6 * phase * phase * phase,
        Planet.venus =>
          -4.40 + .0009 * phase + .000239 * phase * phase - 6.5e-7 * phase * phase * phase,
        Planet.mars => -1.52 + .016 * phase,
        Planet.jupiter => -9.40 + .005 * phase,
        Planet.saturn => -8.88 + .044 * phase,
      };
}

/// The Moon on the map of the day, seen from the middle of the earth. The
/// length is its distance in kilometres.
Way moonAt(double days) {
  final t = days / 36525;
  final d = radians(297.8501921 + 445267.1114034 * t);
  final m = radians(357.5291092 + 35999.0502909 * t);
  final n = radians(134.9633964 + 477198.8675055 * t);
  final f = radians(93.2720950 + 483202.0175233 * t);
  final longitude =
      218.3164477 +
      481267.88123421 * t +
      6.288774 * math.sin(n) +
      1.274027 * math.sin(2 * d - n) +
      .658314 * math.sin(2 * d) +
      .213618 * math.sin(2 * n) -
      .185116 * math.sin(m) -
      .114332 * math.sin(2 * f) +
      .058793 * math.sin(2 * d - 2 * n) +
      .057066 * math.sin(2 * d - m - n) +
      .053322 * math.sin(2 * d + n) +
      .045758 * math.sin(2 * d - m) -
      .040923 * math.sin(m - n) -
      .034720 * math.sin(d) -
      .030383 * math.sin(m + n);
  final latitude =
      5.128122 * math.sin(f) +
      .280602 * math.sin(n + f) +
      .277693 * math.sin(n - f) +
      .173237 * math.sin(2 * d - f) +
      .055413 * math.sin(2 * d - n + f) +
      .046271 * math.sin(2 * d - n - f) +
      .032573 * math.sin(2 * d + f) +
      .017198 * math.sin(2 * n + f);
  final distance =
      385000.56 -
      20905.355 * math.cos(n) -
      3699.111 * math.cos(2 * d - n) -
      2955.968 * math.cos(2 * d) -
      569.925 * math.cos(2 * n) +
      246.158 * math.cos(2 * d - 2 * n) -
      204.586 * math.cos(2 * d - m) -
      170.733 * math.cos(2 * d + n) -
      152.138 * math.cos(2 * d - m - n);
  return _offEcliptic(days)(wayOf(radians(longitude), radians(latitude)) * distance);
}

const earthRadiusKm = 6371.0;

/// How much of the Moon's face is lit, 0 to 1, when [moon] and [sun] are the
/// ways to them.
double moonLit(Way moon, Way sun) => (1 - math.cos(moon.angleTo(sun))) / 2;

/// Size, flatness, tilt, mean longitude, longitude of the near point and of
/// the node, and what each changes by in a century. Standish, "Approximate
/// positions of the planets", JPL, table 1, for 1800 to 2050.
typedef _Elements = (List<double>, List<double>);

const _Elements _earth = (
  [1.00000261, .01671123, -.00001531, 100.46457166, 102.93768193, 0],
  [.00000562, -.00004392, -.01294668, 35999.37244981, .32327364, 0],
);

const _planets = <Planet, _Elements>{
  Planet.mercury: (
    [.38709927, .20563593, 7.00497902, 252.25032350, 77.45779628, 48.33076593],
    [.00000037, .00001906, -.00594749, 149472.67411175, .16047689, -.12534081],
  ),
  Planet.venus: (
    [.72333566, .00677672, 3.39467605, 181.97909950, 131.60246718, 76.67984255],
    [.00000390, -.00004107, -.00078890, 58517.81538729, .00268329, -.27769418],
  ),
  Planet.mars: (
    [1.52371034, .09339410, 1.84969142, -4.55343205, -23.94362959, 49.55953891],
    [.00001847, .00007882, -.00813131, 19140.30268499, .44441088, -.29257343],
  ),
  Planet.jupiter: (
    [5.20288700, .04838624, 1.30439695, 34.39644051, 14.72847983, 100.47390909],
    [-.00011607, -.00013253, -.00183714, 3034.74612775, .21252668, .20469106],
  ),
  Planet.saturn: (
    [9.53667594, .05386179, 2.48599187, 49.95424423, 92.59887831, 113.66242448],
    [-.00125060, -.00050991, .00193609, 1222.49362201, -.41897216, -.28867794],
  ),
};

/// Around the Sun, in the plane of the year 2000, in earth orbits.
Way _orbit(_Elements elements, double days) {
  final t = days / 36525;
  final (at, rate) = elements;
  double now(int i) => at[i] + rate[i] * t;
  final size = now(0), flat = now(1);
  final tilt = radians(now(2)), near = radians(now(4)), node = radians(now(5));
  final mean = radians(now(3)) - near;

  // Kepler's equation, by Newton's method.
  var e = mean + flat * math.sin(mean);
  for (var i = 0; i < 5; i++) {
    e -= (e - flat * math.sin(e) - mean) / (1 - flat * math.cos(e));
  }
  final x = size * (math.cos(e) - flat);
  final y = size * math.sqrt(1 - flat * flat) * math.sin(e);

  final w = near - node;
  final cw = math.cos(w), sw = math.sin(w);
  final cn = math.cos(node), sn = math.sin(node);
  final ci = math.cos(tilt), si = math.sin(tilt);
  return (
    x: (cw * cn - sw * sn * ci) * x + (-sw * cn - cw * sn * ci) * y,
    y: (cw * sn + sw * cn * ci) * x + (-sw * sn + cw * cn * ci) * y,
    z: sw * si * x + cw * si * y,
  );
}
