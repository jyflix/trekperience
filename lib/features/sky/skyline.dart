import 'dart:math' as math;
import 'dart:typed_data';

import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';
import '../../domain/sky/turn.dart';

/// The hills all the way round a camp: how high they stand, in radians, every
/// half degree from north.
///
/// Grown from the trek's own scene, so it has the same kind of mountains and
/// always the same ones. It is a drawing, not the real horizon.
class Skyline {
  Skyline(SceneSpec scene) : tents = (scene.seed * 47 % 360) * math.pi / 180 {
    final n = Noise(scene.seed);
    _peaks = [
      for (var i = 0; i < 24; i++)
        (
          (i + n.range(-.4, .4)) / 24,
          i.isEven ? n.range(.55, 1) : n.range(.28, .62),
          n.range(.04, .075),
        ),
    ];
    final tall = switch (scene.land) {
      Landform.alpine => 7 + 4 * scene.relief,
      Landform.canyon => 8 + 3 * scene.relief,
      Landform.mesa => 4.4,
      Landform.jungle => 4.2,
      Landform.rolling => 4.4 + 2.2 * scene.relief,
      Landform.coast => 1.1,
    };
    far = _ring((a) => _farHill(n, scene.land, a) * tall);
    snow = scene.snowline <= 0 || scene.land == Landform.coast
        ? null
        : _ring((a) {
            final top = _farHill(n, scene.land, a) * tall;
            final jag = (_around(n, a, 46, 7) - .5) * tall * .5;
            final line = tall * lerp(.72, .22, scene.snowline) + jag;
            return math.min(top, math.max(line, top * .35));
          });
    middle = _ring((a) => .7 + _around(n, a, 5, 30) * tall * .42 + _around(n, a, 30, 50) * .35);
    near = _ring((a) => -2.2 + _around(n, a, 4, 60) * 1.6 + _trees(n, scene.flora, a));
  }

  static const steps = 1440;

  /// Summits: where on the ring, how high, how wide to either side.
  late final List<(double, double, double)> _peaks;

  late final Float32List far;

  /// The lower edge of the snow on [far]. Null where there is none.
  late final Float32List? snow;
  late final Float32List middle;

  /// The ground in front, with what grows on it.
  late final Float32List near;

  /// Where the tents would stand if nobody chose: see [LandPainter].
  final double tents;

  static double heightOf(Float32List ring, double azimuth) {
    final at = (azimuth / (2 * math.pi) * steps) % steps;
    final i = at.floor() % steps;
    return lerp(ring[i], ring[(i + 1) % steps], at - at.floor());
  }

  static Float32List _ring(double Function(double turn) height) =>
      Float32List.fromList([for (var i = 0; i < steps; i++) radians(height(i / steps))]);

  /// Noise that closes on itself: [turn] 0 and 1 are the same place.
  static double _around(Noise n, double turn, int waves, double from, {int octaves = 3}) {
    final here = n.layered(from + turn * waves, octaves: octaves);
    if (turn < .85) return here;
    final k = smoothstep(.85, 1, turn);
    return lerp(here, n.layered(from + (turn - 1) * waves, octaves: octaves), k);
  }

  double _farHill(Noise n, Landform land, double a) {
    switch (land) {
      case Landform.alpine || Landform.canyon:
        var h = .2;
        for (final (at, high, wide) in _peaks) {
          final apart = ((a - at + .5) % 1 - .5).abs();
          if (apart < wide) h = math.max(h, high * math.pow(1 - apart / wide, 1.15));
        }
        return h + (_around(n, a, 70, 20, octaves: 4) - .5) * (.07 + .2 * h);
      case Landform.mesa:
        final table = smoothstep(.44, .5, _around(n, a, 9, 3, octaves: 1));
        final step = smoothstep(.56, .6, _around(n, a, 9, 3, octaves: 1));
        return .2 + table * .42 + step * .3 + (_around(n, a, 80, 20) - .5) * .05;
      case Landform.rolling || Landform.jungle:
        return .12 + math.pow(_around(n, a, 9, 3, octaves: 2), 1.3) * .95;
      case Landform.coast:
        return _around(n, a, 5, 3) * smoothstep(.45, .6, _around(n, a, 3, 40, octaves: 1));
    }
  }

  /// What stands out above the ground nearby, in degrees.
  static double _trees(Noise n, Flora flora, double a) {
    final wood = smoothstep(.42, .58, _around(n, a, 7, 120, octaves: 2));
    if (flora == Flora.none) return _around(n, a, 300, 9, octaves: 1) * .35;
    if (wood == 0) return 0;
    // Three rows that do not keep step, so that no two trees look alike.
    var top = 0.0;
    for (final (row, count) in const [(0, 170), (1, 127), (2, 89)]) {
      final at = a * count;
      for (var tree = at.floor() - 1; tree <= at.floor() + 1; tree++) {
        final who = (tree % count) * 7.31 + row * 41.7;
        final middle = tree + .5 + (n.at(who) - .5) * .9;
        final tall = .35 + n.at(who + 3.3) * .65;
        final across = (at - middle).abs() / (.34 + n.at(who + 5.9) * .3);
        if (across >= 1) continue;
        final shape = switch (flora) {
          Flora.conifer => (1 - across) * 4.4,
          Flora.bamboo || Flora.palm => math.pow(1 - across, .7) * 2.8,
          _ => math.pow(1 - across * across, .6) * 2.3,
        };
        top = math.max(top, shape * tall * wood);
      }
    }
    return top;
  }
}
