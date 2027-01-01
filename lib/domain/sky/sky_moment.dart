import 'dart:math' as math;

import 'bodies.dart';
import 'turn.dart';

/// Where someone stands.
typedef Camp = ({double lat, double lng});

/// The whole sky over one camp at one moment.
class SkyMoment {
  SkyMoment(this.camp, this.clock) : days = skyDays(clock) {
    _horizon = horizonAt(days, lat: camp.lat, lng: camp.lng);
    stars = _horizon.after(precession(days));
    sun = stars(sunAt(days)).unit;
    // The Moon is so near that half the earth's width shifts it by up to a
    // degree. Stand at the camp, not in the middle of the earth.
    final centre = _horizon(moonAt(days));
    final here = centre - (x: 0, y: 0, z: earthRadiusKm);
    moon = here.unit;
    lit = moonLit(moon, sun);
  }

  final Camp camp;

  /// India's clock.
  final DateTime clock;
  final double days;
  late final Turn _horizon;

  /// From the star list's axes to east, north and up at the camp.
  late final Turn stars;

  /// Ways to the Sun and the Moon: east, north, up.
  late final Way sun;
  late final Way moon;

  /// The lit part of the Moon's face, 0 to 1.
  late final double lit;

  final _planets = <Planet, Way>{};

  Way planet(Planet planet) => _planets[planet] ??= stars(planetAt(planet, days)).unit;

  /// The point the sky turns around.
  Way get pole => _horizon((x: 0, y: 0, z: 1));

  /// The magnitude of the faintest star to be seen by someone whose eyes are
  /// used to the dark, if there are no clouds. Twilight takes stars away, and
  /// so does a bright Moon.
  double get faintest {
    final sunUp = degrees(sun.altitude);
    final twilight = sunUp <= -18 ? 0.0 : 9.5 * math.pow((sunUp + 18) / 18, 1.5).toDouble();
    return 6.1 - twilight - moonDrowns * 2.3;
  }

  /// How much the Moon spoils the dark, 0 to 1.
  double get moonDrowns {
    final up = moon.altitude;
    if (up <= 0) return 0;
    return math.pow(lit, 1.5).toDouble() * math.sqrt(math.sin(up));
  }

  bool get moonIsUp => moon.altitude > 0;
}

/// One night at a camp, on India's clock.
class SkyNight {
  const SkyNight._({
    required this.camp,
    required this.sunset,
    required this.dark,
    required this.grey,
    required this.sunrise,
  });

  /// The night that [now] is in, or the coming one when it is day.
  factory SkyNight.around(Camp camp, DateTime now) {
    final beforeDawn = now.hour < 12 && _sunUp(camp, now) < _edge;
    return SkyNight.of(camp, beforeDawn ? _shift(now, days: -1) : now);
  }

  /// The night that begins on the evening of [day].
  factory SkyNight.of(Camp camp, DateTime day) {
    final noon = DateTime(day.year, day.month, day.day, 12);
    DateTime crossing(int fromHour, int toHour, double height, {required bool down}) {
      var a = fromHour * 60.0, b = toHour * 60.0;
      while (b - a > .2) {
        final middle = (a + b) / 2;
        final under = _sunUp(camp, _plus(noon, middle)) < height;
        if (under == down) {
          b = middle;
        } else {
          a = middle;
        }
      }
      return _plus(noon, b);
    }

    // Noon is 0. The Sun is lowest about twelve hours later, everywhere.
    return SkyNight._(
      camp: camp,
      sunset: crossing(3, 12, _edge, down: true),
      dark: crossing(3, 12, -18, down: true),
      grey: crossing(12, 21, -18, down: false),
      sunrise: crossing(12, 21, _edge, down: false),
    );
  }

  /// The top of the Sun on the horizon, light bent by the air included.
  static const _edge = -.833;

  static double _sunUp(Camp camp, DateTime clock) => degrees(SkyMoment(camp, clock).sun.altitude);

  static DateTime _plus(DateTime noon, double minutes) =>
      DateTime(noon.year, noon.month, noon.day, 12, 0, (minutes * 60).round());

  static DateTime _shift(DateTime d, {required int days}) =>
      DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

  final Camp camp;
  final DateTime sunset;

  /// The last of the evening light is gone.
  final DateTime dark;

  /// The first grey of morning.
  final DateTime grey;
  final DateTime sunrise;

  Duration get length => sunrise.difference(sunset);

  /// A moment of this night, 0 at sunset and 1 at sunrise.
  DateTime at(double t) =>
      sunset.add(Duration(milliseconds: (length.inMilliseconds * t.clamp(0.0, 1.0)).round()));

  /// Where [clock] is in this night, 0 at sunset and 1 at sunrise. Outside it
  /// for a time by day.
  double share(DateTime clock) => clock.difference(sunset).inMilliseconds / length.inMilliseconds;

  bool holds(DateTime clock) => !clock.isBefore(sunset) && !clock.isAfter(sunrise);

  /// A good moment to begin: properly dark, on a whole five minutes.
  DateTime get opening {
    final late = (dark.minute % 5 == 0 && dark.second == 0) ? 0 : 5 - dark.minute % 5;
    return DateTime(dark.year, dark.month, dark.day, dark.hour, dark.minute + late);
  }
}
