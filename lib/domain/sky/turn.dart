import 'dart:math' as math;

/// A direction, or any three numbers that belong together.
///
/// Two kinds of axes are in use. On the sky's own map, x points to the spring
/// point and z to the pole. At a camp, x is east, y north and z straight up.
typedef Way = ({double x, double y, double z});

Way wayOf(double longitude, double latitude) => (
  x: math.cos(latitude) * math.cos(longitude),
  y: math.cos(latitude) * math.sin(longitude),
  z: math.sin(latitude),
);

/// Where a compass bearing and a height above the horizon point, in radians.
Way wayTowards(double azimuth, double altitude) => (
  x: math.cos(altitude) * math.sin(azimuth),
  y: math.cos(altitude) * math.cos(azimuth),
  z: math.sin(altitude),
);

extension Ways on Way {
  double get length => math.sqrt(x * x + y * y + z * z);

  Way get unit {
    final l = length;
    return l == 0 ? this : this * (1 / l);
  }

  Way operator +(Way o) => (x: x + o.x, y: y + o.y, z: z + o.z);
  Way operator -(Way o) => (x: x - o.x, y: y - o.y, z: z - o.z);
  Way operator *(double k) => (x: x * k, y: y * k, z: z * k);

  double dot(Way o) => x * o.x + y * o.y + z * o.z;

  Way cross(Way o) => (x: y * o.z - z * o.y, y: z * o.x - x * o.z, z: x * o.y - y * o.x);

  /// At a camp: radians clockwise from north, 0 to 2π.
  double get azimuth {
    final a = math.atan2(x, y);
    return a < 0 ? a + 2 * math.pi : a;
  }

  /// At a camp: radians above the horizon.
  double get altitude => math.asin((z / length).clamp(-1.0, 1.0));

  /// The angle to [o] in radians, exact also when it is small.
  double angleTo(Way o) => math.atan2(cross(o).length, dot(o));
}

/// A turn of the axes: three rows, each one of the new axes written in the old.
class Turn {
  const Turn(this.a, this.b, this.c);

  static const none = Turn((x: 1, y: 0, z: 0), (x: 0, y: 1, z: 0), (x: 0, y: 0, z: 1));

  /// About the z axis, so that what stood at longitude [angle] is now at 0.
  factory Turn.aboutZ(double angle) {
    final s = math.sin(angle), c = math.cos(angle);
    return Turn((x: c, y: s, z: 0), (x: -s, y: c, z: 0), (x: 0, y: 0, z: 1));
  }

  factory Turn.aboutY(double angle) {
    final s = math.sin(angle), c = math.cos(angle);
    return Turn((x: c, y: 0, z: -s), (x: 0, y: 1, z: 0), (x: s, y: 0, z: c));
  }

  factory Turn.aboutX(double angle) {
    final s = math.sin(angle), c = math.cos(angle);
    return Turn((x: 1, y: 0, z: 0), (x: 0, y: c, z: s), (x: 0, y: -s, z: c));
  }

  final Way a;
  final Way b;
  final Way c;

  Way call(Way v) => (x: a.dot(v), y: b.dot(v), z: c.dot(v));

  /// Undoes the turn.
  Way back(Way v) => a * v.x + b * v.y + c * v.z;

  /// First [first], then this.
  Turn after(Turn first) => Turn(first.back(a), first.back(b), first.back(c));

  Turn get undone =>
      Turn((x: a.x, y: b.x, z: c.x), (x: a.y, y: b.y, z: c.y), (x: a.z, y: b.z, z: c.z));
}

double radians(double degrees) => degrees * math.pi / 180;

double degrees(double radians) => radians * 180 / math.pi;

/// The short way round from [from] to [to], between -π and π.
double turnBetween(double from, double to) {
  final d = (to - from) % (2 * math.pi);
  return d > math.pi ? d - 2 * math.pi : d;
}
