import 'dart:math' as math;
import 'dart:ui';

import '../../core/scenery/flora.dart';
import '../../core/scenery/light.dart' show Matter;
import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';

/// The mountain of the welcome, from the last village to the summit.
///
/// The climb is measured in stops: 0 is the village, 1 the forest, 2 the camp
/// and 3 the summit. Everything here is laid out once for a screen size and
/// then only moved past the camera.
///
/// It is built from right to left, because the scenery engine raises the sun on
/// the left. The view mirrors the lot, so the walker heads into the sunrise.
class ClimbWorld {
  ClimbWorld(this.size) {
    _shape();
    _plant();
    _raiseMound();
  }

  /// The range behind the climb. The splash opens on the same one.
  static const range = SceneSpec(
    seed: 23,
    land: Landform.alpine,
    ground: Ground.snow,
    flora: Flora.conifer,
    relief: .42,
    snowline: .9,
    hour: 4.6,
  );

  static const last = 3.0;
  static const village = 1920.0, summit = 3810.0;

  final Size size;

  /// How far one stop is from the next on screen.
  late final double span = size.width * .86;

  /// A near conifer passes the lens faster than the slope does.
  static const moundPace = 1.5;

  late final double _perMetre = size.height * .60 / (summit - village);
  static final _metres = _Spline(const [
    (-1.4, 1740),
    (-.5, 1888),
    (-.2, 1914),
    (0, village),
    (.18, 1948),
    (.5, 2190),
    (.8, 2470),
    (1, 2600),
    (1.16, 2665),
    (1.5, 2930),
    (1.8, 3188),
    (2, 3250),
    (2.22, 3280),
    (2.5, 3470),
    (2.8, 3706),
    (2.93, 3792),
    (3, summit),
    (3.06, 3800),
    (3.3, 3590),
    (3.7, 3300),
    (4.4, 2960),
  ]);
  final _rough = Noise(5);

  late final Path slope;

  /// Snow under the ridge line that catches the light.
  late final Path brow;

  /// Lines of drift below it. They make the slope read as ground, and show that
  /// it moves.
  late final Path drifts;

  /// Trees behind the ridge line, and on the near side of it.
  final Grove farTrees = Grove(material: Matter.conifer, depth: .16, snowy: true);
  final Grove nearTrees = Grove(material: Matter.conifer, snowy: true);

  /// The dark ground at our own feet.
  late final Path mound;
  final Grove moundTrees = Grove(material: Matter.conifer, snowy: true);

  /// Steps in the snow, each with the place on the climb it belongs to.
  final List<(double, Offset)> prints = [];

  /// What an altimeter would show at [u].
  static double metres(double u) => _metres.at(u);

  /// The ridge line in the world's own coordinates.
  Offset at(double u) => Offset(-u * span, -_lift(u));

  double _lift(double u) {
    final flat = smoothstep(0, .12, (u - u.roundToDouble()).abs());
    final grain = (_rough.layered(u * 7 + 40, octaves: 3) - .5) * size.height * .012;
    return (_metres.at(u) - village) * _perMetre + grain * flat;
  }

  /// Where the walker stands on screen, before mirroring. Early on the slope
  /// needs the room ahead; the summit belongs in the middle.
  Offset stand(double u) => Offset(
    size.width * (1 - lerp(.33, .5, smoothstep(1.6, 3, u))),
    size.height * lerp(.655, .565, smoothstep(1.2, 3, u)),
  );

  /// The range is painted larger than the screen, so that it has somewhere to go.
  late final Size rangeSize = Size(size.width * 1.42, size.height * 1.24);

  /// Where the range lies behind the screen. It sinks as you climb past it, and
  /// falls back a little as you walk.
  Offset rangeAt(double u) {
    final ahead = 1 - clamp01(u / last);
    return Offset(
      (size.width - rangeSize.width) * ahead,
      (size.height - rangeSize.height) * ahead * ahead * .8,
    );
  }

  void _shape() {
    const from = -1.4, to = 4.4;
    final steps = ((to - from) * span / 7).round();
    final line = <Offset>[for (var i = 0; i <= steps; i++) at(lerp(from, to, i / steps))];
    final deep = size.height * 1.4;
    slope = Path()
      ..addPolygon([...line, Offset(line.last.dx, deep), Offset(line.first.dx, deep)], true);

    // The light lies on the crest in facets, like on the range behind.
    final under = <Offset>[];
    for (var i = 0; i <= steps; i += 4) {
      final p = line[i];
      final thick =
          size.height * lerp(.007, .034, math.pow(_rough.at(i * .17 + 9), 1.6).toDouble());
      under.add(p.translate(_rough.at(i * .7) * 10 - 5, thick));
    }
    brow = Path()..addPolygon([...line, ...under.reversed], true);

    drifts = Path();
    for (var k = 1; k <= 6; k++) {
      final gap = size.height * .034 * k * (1 + k * .16);
      for (var i = 0; i < steps; i += 9) {
        // Broken into strokes of wind, not ruled across the whole slope.
        final start = i + (_rough.at(i * .9 + k * 17) * 8).round();
        final end = math.min(steps, start + 6 + (_rough.at(i * 1.3 + k * 5) * 12).round());
        if (_rough.at(i * .5 + k * 31) < .42 || start + 2 > end) continue;
        final a = line[start], b = line[end];
        final bend = line[(start + end) ~/ 2];
        drifts
          ..moveTo(a.dx, a.dy + gap)
          ..quadraticBezierTo(
            2 * bend.dx - (a.dx + b.dx) / 2,
            2 * bend.dy - (a.dy + b.dy) / 2 + gap + 2,
            b.dx,
            b.dy + gap,
          );
      }
    }

    final stride = size.width * .021;
    final count = (last * span / stride).floor();
    for (var i = 1; i < count; i++) {
      final u = i * stride / span;
      prints.add((u, at(u).translate(0, i.isEven ? 4.6 : 7.4)));
    }
  }

  void _plant() {
    final n = Noise(61);
    final h = size.height;
    for (var u = .30; u < 1.74; u += n.range(.045, .10)) {
      // The trees get smaller towards the treeline, then stop.
      final young = lerp(1, .5, smoothstep(1.1, 1.74, u));
      farTrees.conifer(
        at(u).translate(0, h * n.range(.006, .018)),
        h * n.range(.072, .128) * young,
        n,
      );
    }
    for (final (u, down, tall) in const [
      (.40, .060, .150),
      (.52, .105, .175),
      (.86, .070, .160),
      (1.16, .085, .165),
      (1.30, .055, .120),
      (1.47, .090, .125),
      (-.62, .060, .150),
      (-.78, .050, .130),
    ]) {
      nearTrees.conifer(at(u).translate(0, h * down), h * tall, n);
    }
  }

  void _raiseMound() {
    final n = Noise(17);
    final w = size.width, h = size.height;
    final wide = last * span * moundPace + w * 2;
    final points = <Offset>[
      for (var x = -w; x <= wide; x += 12)
        Offset(-x, (n.layered(x / w * 1.9 + 3, octaves: 3) - .5) * h * .055),
    ];
    mound = Path()..addPolygon([...points, Offset(-wide, h), Offset(w, h)], true);
    // They cross between two stops, never while there is something to read.
    for (final (x, tall) in const [
      (1.02, .30),
      (1.16, .24),
      (1.86, .20),
      (2.36, .28),
      (2.50, .34),
      (3.18, .17),
    ]) {
      moundTrees.conifer(Offset(-x * w, h * .045), h * tall, n);
    }
  }
}

/// A smooth line through points that never overshoots them.
class _Spline {
  _Spline(this._points) {
    final n = _points.length;
    double slope(int i) =>
        (_points[i + 1].$2 - _points[i].$2) / (_points[i + 1].$1 - _points[i].$1);
    _tangents = [
      for (var i = 0; i < n; i++)
        if (i == 0)
          slope(0)
        else if (i == n - 1)
          slope(n - 2)
        else if (slope(i - 1) * slope(i) <= 0)
          0
        else
          2 / (1 / slope(i - 1) + 1 / slope(i)),
    ];
  }

  final List<(double, double)> _points;
  late final List<double> _tangents;

  double at(double x) {
    if (x <= _points.first.$1) return _points.first.$2;
    if (x >= _points.last.$1) return _points.last.$2;
    var i = 0;
    while (_points[i + 1].$1 < x) {
      i++;
    }
    final (x0, y0) = _points[i];
    final (x1, y1) = _points[i + 1];
    final w = x1 - x0, t = (x - x0) / w;
    final t2 = t * t, t3 = t2 * t;
    return y0 * (2 * t3 - 3 * t2 + 1) +
        _tangents[i] * w * (t3 - 2 * t2 + t) +
        y1 * (3 * t2 - 2 * t3) +
        _tangents[i + 1] * w * (t3 - t2);
  }
}
