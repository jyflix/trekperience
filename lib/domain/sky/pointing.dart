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
