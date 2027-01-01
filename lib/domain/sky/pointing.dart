import 'dart:math' as math;

import 'turn.dart';

/// How a phone is held, worked out from its sensors.
///
/// The phone's own axes: x to the right of the screen, y to its top, z out of
/// the glass towards the face. At rest the accelerometer feels the ground push
/// back, so it reads straight up. The turn that comes out takes a direction on
/// the phone to east, north and up.

/// How the phone is held if [push] is up and [field] is the earth's magnetism.
/// Null when the two are in line, and there is no telling where north is.
///
/// North is the compass's, which in India is within about three degrees of the
/// true one: less than what a phone's compass is out by anyway.
Turn? heldBy({required Way push, required Way field}) {
  if (push.length == 0 || field.length == 0) return null;
  final up = push.unit;
  final east = field.unit.cross(up);
  if (east.length < .08) return null;
  return Turn(east.unit, up.cross(east.unit), up);
}

/// Where the back of the phone looks.
Way aheadOf(Turn held) => held((x: 0, y: 0, z: -1));

/// Keeps [held] up to date: the gyroscope says at once how the phone turns, and
/// forgets slowly; the other two are shaky and never forget. Each corrects the
/// other.
class SteadyHand {
  /// How long the gyroscope is trusted before the others pull it straight, in
  /// seconds. Without one they have to do it all, and faster.
  static const _withSpin = .7;
  static const _withoutSpin = .18;

  Turn? held;

  /// Moves on by [seconds]. [spin] is the gyroscope, radians a second about the
  /// phone's axes; [measured] comes from [heldBy].
  void step(double seconds, {Way? spin, Turn? measured}) {
    final before = held;
    if (before == null) {
      held = measured;
      return;
    }
    var now = before;
    if (spin != null) {
      // East, north and up stand still; seen from the phone they turn back.
      Way turned(Way w) => w + w.cross(spin) * seconds;
      now = _straight(turned(now.b), turned(now.c));
    }
    if (measured != null) {
      final apart = now.c.angleTo(measured.c) + now.b.angleTo(measured.b);
      if (apart > 2.4) {
        now = measured;
      } else {
        final pull = 1 - math.exp(-seconds / (spin == null ? _withoutSpin : _withSpin));
        now = _straight(now.b + (measured.b - now.b) * pull, now.c + (measured.c - now.c) * pull);
      }
    }
    held = now;
  }

  /// Three axes at right angles again, from a north and an up that are nearly.
  static Turn _straight(Way north, Way up) {
    final c = up.unit;
    final a = north.cross(c).unit;
    return Turn(a, c.cross(a), c);
  }
}

/// Takes the phone's own magnetism out of its compass.
///
/// A phone is full of magnets. Android removes them before an app sees the
/// numbers, an iPhone hands them over as they are. The earth's part has the
/// same strength whichever way the phone is turned, so the readings lie on a
/// ball, and the middle of that ball is what the phone itself adds.
class CompassCare {
  /// The earth's field in India is 38 to 53 microtesla. Some room either side.
  static const _weakest = 28.0, _strongest = 66.0;

  final _seen = <Way>[];
  Way? _own;

  /// Whether the last reading looked like the earth and nothing else.
  bool get trusted => _trusted;
  bool _trusted = false;

  /// What is left of [reading] when the phone's own part is gone.
  Way clean(Way reading) {
    _remember(reading);
    final left = reading - (_own ?? (x: 0, y: 0, z: 0));
    final strength = left.length;
    _trusted = strength > _weakest && strength < _strongest;
    return left;
  }

  void _remember(Way reading) {
    // Only readings that differ teach anything.
    if (_seen.any((w) => (w - reading).length < 6)) return;
    _seen.add(reading);
    if (_seen.length > 60) _seen.removeAt(0);
    if (_seen.length >= 9) _own = _middle() ?? _own;
  }

  /// The ball closest to all readings: |w|² = 2 w·m + k, solved by least
  /// squares. Null while the phone has not been turned far enough to tell.
  Way? _middle() {
    final mean = _seen.reduce((a, b) => a + b) * (1 / _seen.length);
    // Turned only about one axis, the readings lie in a plane, and a ball
    // through a circle can have its middle anywhere.
    final rows = List.generate(4, (_) => List.filled(5, 0.0));
    for (final w in _seen) {
      final d = w - mean;
      final row = [d.x, d.y, d.z, 1.0, d.dot(d)];
      for (var i = 0; i < 4; i++) {
        for (var j = 0; j < 5; j++) {
          rows[i][j] += row[i] * row[j] / _seen.length;
        }
      }
    }
    final size = math.sqrt(rows[0][0] + rows[1][1] + rows[2][2]);
    for (var i = 0; i < 4; i++) {
      var best = i;
      for (var r = i + 1; r < 4; r++) {
        if (rows[r][i].abs() > rows[best][i].abs()) best = r;
      }
      if (rows[best][i].abs() < (i < 3 ? size * size * .035 : 1e-9)) return null;
      final swap = rows[i];
      rows[i] = rows[best];
      rows[best] = swap;
      for (var r = 0; r < 4; r++) {
        if (r == i) continue;
        final k = rows[r][i] / rows[i][i];
        for (var c = i; c < 5; c++) {
          rows[r][c] -= rows[i][c] * k;
        }
      }
    }
    final middle = (
      x: rows[0][4] / rows[0][0] / 2,
      y: rows[1][4] / rows[1][1] / 2,
      z: rows[2][4] / rows[2][2] / 2,
    );
    final radius = math.sqrt(math.max(0, rows[3][4] / rows[3][3] + middle.dot(middle)));
    return radius > _weakest && radius < _strongest ? middle + mean : null;
  }
}
