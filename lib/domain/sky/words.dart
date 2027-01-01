import 'turn.dart';

const _directions = [
  'north',
  'north-east',
  'east',
  'south-east',
  'south',
  'south-west',
  'west',
  'north-west',
];

/// The nearest of the eight directions, for an azimuth in radians.
String directionOf(double azimuth) => _directions[(degrees(azimuth) / 45).round() % 8];

/// "halfway up", for a height in radians.
String heightWords(double altitude) => switch (degrees(altitude)) {
  < 0 => 'below the horizon',
  < 12 => 'just over the horizon',
  < 28 => 'low',
  < 55 => 'halfway up',
  < 76 => 'high up',
  _ => 'almost overhead',
};

/// "In the south-east, halfway up". Overhead has no direction worth naming.
String whereWords(Way way) {
  final height = heightWords(way.altitude);
  if (degrees(way.altitude) >= 76) return 'Almost overhead';
  if (way.altitude < 0) return 'Below the horizon';
  final direction = directionOf(way.azimuth);
  return height == 'low' ? 'Low in the $direction' : 'In the $direction, $height';
}

/// How to move from looking at [from] to looking at [to], or null when it is in
/// front already: "Turn left and look higher".
String? turnWords(Way from, Way to) {
  if (from.angleTo(to) < .28) return null;
  final round = turnBetween(from.azimuth, to.azimuth);
  final rise = to.altitude - from.altitude;
  final side = switch (round) {
    _ when degrees(to.altitude) > 76 => '',
    > 2.4 || < -2.4 => 'Turn round',
    > .2 => 'Turn right',
    < -.2 => 'Turn left',
    _ => '',
  };
  final height = switch (rise) {
    > .2 => 'look higher',
    < -.2 => 'look lower',
    _ => '',
  };
  if (side.isEmpty && height.isEmpty) return null;
  if (height.isEmpty) return side;
  return side.isEmpty ? 'Look${height.substring(4)}' : '$side and $height';
}

/// A fist at the end of a stretched arm covers about ten degrees.
int fistsUp(double altitude) => (degrees(altitude) / 10).round();
