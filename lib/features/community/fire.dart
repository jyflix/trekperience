import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../domain/domain.dart';

/// How much has been shared in the last seven days.
int sharedThisWeek(Iterable<Post> posts, DateTime now) =>
    posts.where((p) => !p.at.isAfter(now) && now.difference(p.at) < const Duration(days: 7)).length;

/// How high the fire burns for a week with [shared] posts, .2 to 1.
///
/// The first few posts raise it a lot and the twentieth hardly at all, the way
/// wood does. It never goes out by itself.
double fireSize(int shared) => .2 + .8 * (1 - math.exp(-shared / 6));

/// Left over when the campfire is closed: embers and one small flame.
const double embers = .06;

/// One glowing speck. Distances are in flame heights, with up being positive.
class Spark {
  Spark({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
  });

  double x, y, vx, vy;
  double age = 0;
  final double life;
  final double size;

  /// 1 white hot, 0 gone.
  double get heat => clamp01(1 - age / life);
}

/// The fire as it burns: how high, how hard it is being blown on, and every
/// spark in the air. It knows nothing about pixels.
class Fire extends ChangeNotifier {
  Fire({double size = .6}) : _size = size, burn = size;

  /// The air cannot hold more. Keeps a child with fast fingers from slowing
  /// the phone down.
  static const maxSparks = 170;

  final _random = math.Random(4);
  final sparks = <Spark>[];

  double time = 3;

  /// Where the flames are now, always on the way to [size].
  double burn;

  double _size;
  double get size => _size;
  set size(double value) => _size = clamp01(value);

  /// Someone leaning in and blowing, 0 to 1. Flattens the flames and lights up
  /// the embers; letting go lets them leap.
  double breath = 0;

  /// Heat from a poke, a breath or a new post. Burns off within a second or so.
  double surge = 0;

  double _due = 0;

  /// The height of the flames right now.
  double get height => clamp01(burn * (1 - .45 * breath) + surge * .42);

  /// How brightly it lights the faces around it.
  double get glow => clamp01(.28 + .72 * math.max(height, breath));

  void step(double dt) {
    time += dt;
    burn = lerp(burn, _size, 1 - math.exp(-dt * 1.9));
    surge *= math.exp(-dt * 1.7);
    _due += dt * (1.5 + 9 * burn + 46 * breath);
    while (_due >= 1) {
      _due--;
      _rise();
    }
    for (final s in sparks) {
      s.age += dt;
      // Warm air lifts them, and carries them from side to side.
      s.vx += (math.sin(s.y * 7 + time * 2.6 + s.life * 9) * .55 - s.vx * .9) * dt;
      s.vy += (.30 - s.vy * .55) * dt;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
    }
    sparks.removeWhere((s) => s.age >= s.life);
    notifyListeners();
  }

  /// Stands still at its full height, for people who asked for less movement.
  void hold() {
    burn = _size;
    surge = breath = 0;
    sparks.clear();
    notifyListeners();
  }

  void _rise() => _add(
    x: _between(-.16, .16) * (.5 + burn),
    y: _between(.02, .34) * (.3 + burn),
    vx: _between(-.16, .16),
    vy: _between(.35, .85) + breath * .5,
    life: _between(.9, 2.1),
  );

  /// A touch at [x], [y] knocks a few sparks loose there.
  void poke(double x, double y) {
    surge = math.min(1, surge + .16);
    for (var i = 0; i < 12; i++) {
      final angle = _between(.15, .85) * math.pi;
      final push = _between(.35, 1.05);
      _add(
        x: x + _between(-.03, .03),
        y: math.max(.02, y),
        vx: math.cos(angle) * push,
        vy: math.sin(angle) * push,
        life: _between(.6, 1.6),
      );
    }
  }

  /// The breath is let go: the whole fire leaps.
  void leap() {
    surge = 1;
    for (var i = 0; i < 46; i++) {
      final out = _between(-1, 1);
      _add(
        x: out * .2,
        y: _between(.25, .85) * (1 - out.abs() * .5),
        vx: out * _between(.2, 1.1),
        vy: _between(.5, 2.1),
        life: _between(.8, 2.6),
      );
    }
  }

  void _add({
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double life,
  }) {
    if (sparks.length >= maxSparks) return;
    sparks.add(Spark(x: x, y: y, vx: vx, vy: vy, life: life, size: _between(.006, .016)));
  }

  double _between(double a, double b) => a + (b - a) * _random.nextDouble();
}
