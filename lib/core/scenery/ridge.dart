import 'dart:math' as math;
import 'dart:ui';

import 'light.dart';
import 'noise.dart';

/// One range of hills, cut like a sheet of paper and lit like a mountain.
///
/// A ridge is built once from its skyline and then painted for any light. Each
/// summit drops a crooked spine; the land on one side of the spine faces the
/// sun and the other is in shade, and the two swap as the sun crosses.
class Ridge {
  Ridge._(this.size, this.base, this.depth, this.skyline);

  final Size size;

  /// Where the ridge meets the haze at its foot.
  final double base;

  /// 0 near, 1 on the horizon.
  final double depth;
  final List<Offset> skyline;

  late final Path body = _closed(skyline);
  final Path _shadeRight = Path();
  final Path _shadeLeft = Path();
  final Path _ribs = Path();
  Path? _snow;
  Path? _snowShadeRight;
  Path? _snowShadeLeft;
  final Path _strata = Path();
  bool _hasStrata = false;

  /// Grass along the top edge, for plateaus.
  bool _turf = false;
  bool _soft = false;

  late final double top = skyline.fold<double>(
    base,
    (m, p) => math.min(m, p.dy),
  );

  /// Overscan on each side, so a ridge can slide with parallax.
  static const bleed = .18;
  static const _steps = 168;

  Path _closed(List<Offset> line) {
    final p = Path()..moveTo(line.first.dx, size.height * 1.05);
    for (final o in line) {
      p.lineTo(o.dx, o.dy);
    }
    return p
      ..lineTo(line.last.dx, size.height * 1.05)
      ..close();
  }

  double heightAt(double x) {
    final w = skyline.last.dx - skyline.first.dx;
    final f = clamp01((x - skyline.first.dx) / w) * (skyline.length - 1);
    final i = math.min(f.floor(), skyline.length - 2);
    return lerp(skyline[i].dy, skyline[i + 1].dy, f - i);
  }

  // ---------------------------------------------------------------- builders

  /// Sharp summits. [peaks] are (x 0-1, height 0-1, half-width 0-1).
  factory Ridge.alpine(
    Noise n,
    Size size, {
    required double base,
    required double height,
    required double depth,
    required List<(double, double, double)> peaks,
    double crag = .1,
    double snowline = 0,
  }) {
    final line = _sample(
      size,
      (u) {
        var h = 0.0;
        for (final (c, ph, hw) in peaks) {
          final t = 1 - (u - c).abs() / hw;
          if (t > 0) h = math.max(h, ph * math.pow(t, 1.18));
        }
        final rough =
            (n.layered(u * 15 + depth * 40, octaves: 5, gain: .55) - .5) * crag;
        final floor = .06 + n.at(u * 3) * .05;
        return math.max(h + rough * (.35 + h), floor + rough * .4);
      },
      base,
      height,
    );
    final r = Ridge._(size, base, depth, line);
    r._cutFaces(n, zig: 1);
    if (snowline > 0) r._laySnow(n, snowline);
    return r;
  }

  /// Rounded grassland hills.
  factory Ridge.rolling(
    Noise n,
    Size size, {
    required double base,
    required double height,
    required double depth,
    double waves = 2.2,
    double rough = .03,
    double snowline = 0,
  }) {
    final off = n.range(0, 90);
    final line = _sample(
      size,
      (u) {
        final big = n.layered(u * waves + off, octaves: 2, gain: .35);
        final fine = (n.layered(u * 22 + off, octaves: 3) - .5) * rough;
        return .16 + math.pow(big, 1.25) * .98 + fine;
      },
      base,
      height,
    );
    final r = Ridge._(size, base, depth, line);
    r._cutFaces(n, zig: .35, soft: true);
    if (snowline > 0) r._laySnow(n, snowline);
    return r;
  }

  /// Flat-topped basalt tables with stepped cliffs. Each of [tables] is
  /// (left 0-1, right 0-1, height 0-1).
  factory Ridge.mesa(
    Noise n,
    Size size, {
    required double base,
    required double height,
    required double depth,
    required List<(double, double, double)> tables,
  }) {
    // Basalt flows erode into steps: cliff, ledge, cliff, ledge, then a long
    // green skirt. Step widths are the same for every table.
    double steps(double d) {
      if (d < .012) return lerp(1, .76, d / .012);
      if (d < .052) return lerp(.76, .70, (d - .012) / .04);
      if (d < .064) return lerp(.70, .50, (d - .052) / .012);
      if (d < .118) return lerp(.50, .44, (d - .064) / .054);
      if (d < .130) return lerp(.44, .33, (d - .118) / .012);
      return .33 * math.pow(1 - clamp01((d - .130) / .36), 1.5);
    }

    double profile(double u) {
      var h = .05 + n.layered(u * 5) * .15;
      for (final (l, r, th) in tables) {
        final d = u < l ? l - u : (u > r ? u - r : 0.0);
        final top = d == 0
            ? th * (1 + (n.layered(u * 9) - .5) * .07)
            : th * steps(d);
        h = math.max(h, top + (n.layered(u * 42) - .5) * .012);
      }
      return h;
    }

    final line = _sample(size, profile, base, height);
    final r = Ridge._(size, base, depth, line);
    r._cutFaces(n, zig: .4);
    r._strataLines(n, lines: 8, dip: 0);
    r._turf = true;
    return r;
  }

  /// Folded, serrated desert ranges.
  factory Ridge.folded(
    Noise n,
    Size size, {
    required double base,
    required double height,
    required double depth,
    required List<(double, double, double)> peaks,
    double snowline = 0,
  }) {
    final line = _sample(
      size,
      (u) {
        var h = 0.0;
        for (final (c, ph, hw) in peaks) {
          final t = 1 - (u - c).abs() / hw;
          if (t > 0) h = math.max(h, ph * math.pow(t, .92));
        }
        final saw = (u * 26 + n.at(u * 6) * 2) % 1;
        return math.max(h, .1) +
            (saw - .5) * .045 +
            (n.layered(u * 18) - .5) * .05;
      },
      base,
      height,
    );
    final r = Ridge._(size, base, depth, line);
    r._cutFaces(n, zig: 1.25);
    r._strataLines(n, lines: 9, dip: .22);
    if (snowline > 0) r._laySnow(n, snowline);
    return r;
  }

  static List<Offset> _sample(
    Size size,
    num Function(double u) h,
    double base,
    double height,
  ) => [
    for (var i = 0; i <= _steps; i++)
      () {
        final u = lerp(-bleed, 1 + bleed, i / _steps);
        return Offset(u * size.width, base - h(u).toDouble() * height);
      }(),
  ];

  // ------------------------------------------------------------------- faces

  void _cutFaces(Noise n, {required double zig, bool soft = false}) {
    _soft = soft;
    final window = soft ? 12 : 5;
    final summits = <int>[];
    for (var i = window; i < skyline.length - window; i++) {
      var isTop = true;
      for (var k = 1; k <= window && isTop; k++) {
        if (skyline[i - k].dy < skyline[i].dy ||
            skyline[i + k].dy <= skyline[i].dy) {
          isTop = false;
        }
      }
      if (isTop && base - skyline[i].dy > size.height * .03) summits.add(i);
    }

    for (var s = 0; s < summits.length; s++) {
      final at = summits[s];
      final from = s == 0 ? 0 : _lowest(summits[s - 1], at);
      final to = s == summits.length - 1
          ? skyline.length - 1
          : _lowest(at, summits[s + 1]);
      final summit = skyline[at];
      final drop = base - summit.dy;
      final foot = base + size.height * .02;
      final spread = (skyline[to].dx - skyline[from].dx) * .5;

      // The spine wanders down from the summit.
      final spine = <Offset>[summit];
      final bends = soft ? 4 : 7;
      var x = summit.dx;
      final lean = n.range(-.10, .10) * spread;
      for (var b = 1; b <= bends; b++) {
        final t = b / bends;
        final swing =
            (b.isOdd ? 1 : -1) *
            spread *
            .13 *
            zig *
            n.range(.5, 1.2) *
            (1 - t * .3);
        x = summit.dx + lean * t + swing + spread * .05 * t;
        spine.add(Offset(x, summit.dy + (foot - summit.dy) * t));
      }

      if (soft) {
        _addFold(_shadeRight, skyline.sublist(at, to + 1), foot, n);
        _addFold(
          _shadeLeft,
          skyline.sublist(from, at + 1).reversed.toList(),
          foot,
          n,
        );
        continue;
      }
      _addShade(_shadeRight, skyline.sublist(at, to + 1), spine, foot, n);
      _addShade(
        _shadeLeft,
        skyline.sublist(from, at + 1).reversed.toList(),
        spine,
        foot,
        n,
      );

      // Secondary ribs break up the big planes.
      {
        for (final dir in const [-1, 1]) {
          final edge = dir < 0 ? from : to;
          final ribs = 2 + (n.next() * 2).floor();
          for (var k = 0; k < ribs; k++) {
            final i = (at + (edge - at) * n.range(.16, .74)).round();
            final p = skyline[i];
            final len = drop * n.range(.22, .5);
            final w = spread * n.range(.07, .15);
            _ribs
              ..moveTo(p.dx, p.dy)
              ..lineTo(p.dx + dir * w * .25, p.dy + len * .45)
              ..lineTo(p.dx + dir * w * 1.5, p.dy + len)
              ..lineTo(p.dx + dir * w * 1.15, p.dy + len * .42)
              ..close();
          }
        }
      }
    }
  }

  /// On grass the light turns gradually, so the shade is one sweeping curve.
  void _addFold(Path into, List<Offset> edge, double foot, Noise n) {
    final top = edge.first, valley = edge.last;
    final span = valley.dx - top.dx;
    into.moveTo(top.dx, top.dy);
    for (final p in edge.skip(1)) {
      into.lineTo(p.dx, p.dy);
    }
    into
      ..lineTo(valley.dx, size.height * 1.05)
      ..lineTo(top.dx + span * .6, size.height * 1.05)
      ..lineTo(top.dx + span * .55, foot)
      ..cubicTo(
        top.dx + span * n.range(.62, .78),
        lerp(top.dy, foot, .62),
        top.dx + span * n.range(.05, .2),
        lerp(top.dy, foot, .42),
        top.dx,
        top.dy,
      )
      ..close();
  }

  int _lowest(int a, int b) {
    var at = a;
    for (var i = a; i <= b; i++) {
      if (skyline[i].dy > skyline[at].dy) at = i;
    }
    return at;
  }

  void _addShade(
    Path into,
    List<Offset> edge,
    List<Offset> spine,
    double foot,
    Noise n,
  ) {
    into.moveTo(spine.first.dx, spine.first.dy);
    for (final p in edge.skip(1)) {
      into.lineTo(p.dx, p.dy);
    }
    final valley = edge.last;
    final span = valley.dx - spine.first.dx;
    into
      ..lineTo(valley.dx - span * .10, lerp(valley.dy, foot, .4))
      ..lineTo(valley.dx + span * .04, lerp(valley.dy, foot, .7))
      ..lineTo(valley.dx - span * .06, foot)
      ..lineTo(valley.dx - span * .02, size.height * 1.05)
      ..lineTo(spine.last.dx, size.height * 1.05);
    for (final p in spine.reversed) {
      into.lineTo(p.dx, p.dy);
    }
    into.close();
  }

  void _laySnow(Noise n, double amount) {
    final tall = base - top;
    final level = top + tall * lerp(.12, 1.02, amount);
    final lower = <Offset>[];
    var down = true;
    for (
      var x = skyline.last.dx;
      x > skyline.first.dx;
      x -= size.width * n.range(.009, .030)
    ) {
      // Snow hangs lower in the gullies, which is where the skyline dips, and
      // now and then a couloir carries it a long way down.
      final hang = (heightAt(x) - top) * .30;
      final drift = (n.layered(x / size.width * 5) - .5) * tall * .22;
      final reach = tall * (n.next() > .86 ? .17 : n.range(.015, .07));
      lower.add(Offset(x, level + hang + drift + (down ? reach : -reach * .6)));
      down = !down;
    }
    final cap = Path()..moveTo(skyline.first.dx, top - 8);
    cap.lineTo(skyline.last.dx, top - 8);
    for (final p in lower) {
      cap.lineTo(p.dx, p.dy);
    }
    cap.close();
    final snow = Path.combine(PathOperation.intersect, body, cap);
    _snow = snow;
    _snowShadeRight = Path.combine(PathOperation.intersect, _shadeRight, cap);
    _snowShadeLeft = Path.combine(PathOperation.intersect, _shadeLeft, cap);
  }

  void _strataLines(Noise n, {required int lines, required double dip}) {
    _hasStrata = true;
    final tall = base - top;
    final bands = Path();
    for (var l = 0; l < lines; l++) {
      final y0 = top + tall * (.1 + l / lines * .85);
      final thick = tall * n.range(.012, .03);
      final left = skyline.first.dx, right = skyline.last.dx;
      final upper = <Offset>[], under = <Offset>[];
      for (var i = 0; i <= 28; i++) {
        final x = lerp(left, right, i / 28);
        final tilt = dip * math.sin(x / size.width * 5 + l) * tall * .5;
        final y = y0 + tilt + (n.at(i * .6 + l * 9) - .5) * tall * .035;
        upper.add(Offset(x, y));
        under.add(Offset(x, y + thick * (.5 + n.at(i * .9 + l * 5))));
      }
      bands.addPolygon([...upper, ...under.reversed], true);
    }
    _strata.addPath(
      Path.combine(PathOperation.intersect, body, bands),
      Offset.zero,
    );
  }

  // ------------------------------------------------------------------- paint

  void paint(
    Canvas canvas,
    Light light,
    Color rock, {
    double fog = .7,
    Color? cover,
  }) {
    final rect = Rect.fromLTRB(
      skyline.first.dx,
      top,
      skyline.last.dx,
      math.max(base, top + 1),
    );
    final hazeAtFoot = Color.lerp(light.lit(rock, depth), light.haze, fog)!;
    Paint fill(Color c, [double alpha = 1]) => Paint()
      ..shader = Gradient.linear(rect.topCenter, rect.bottomCenter, [
        c.withValues(alpha: alpha),
        Color.lerp(c, hazeAtFoot, fog)!.withValues(alpha: alpha),
      ]);

    final surface = cover ?? rock;
    canvas.drawPath(body, fill(light.lit(surface, depth)));

    // As the sun crosses, one set of shadows fades out and the other in.
    final right = smoothstep(.35, -.35, light.side);
    final left = 1 - right;
    final shade = light.shaded(surface, depth);
    final weight = _soft ? .46 : .92;
    if (right > .01) canvas.drawPath(_shadeRight, fill(shade, right * weight));
    if (left > .01) canvas.drawPath(_shadeLeft, fill(shade, left * weight));
    canvas.drawPath(_ribs, fill(shade, .38));

    if (_hasStrata) {
      canvas.drawPath(
        _strata,
        fill(light.shaded(rock, depth), cover == null ? .34 : .55),
      );
    }

    final snow = _snow;
    if (snow != null) {
      canvas.drawPath(snow, fill(light.lit(Matter.snow, depth * .8)));
      final blue = light.shaded(Matter.snow, depth * .8);
      if (right > .01) {
        canvas.drawPath(_snowShadeRight!, fill(blue, right * .95));
      }
      if (left > .01) canvas.drawPath(_snowShadeLeft!, fill(blue, left * .95));
    }

    // A thread of light along the skyline, strongest when the sun is low.
    final low = light.night > .6
        ? .12
        : .18 + .4 * (1 - math.sin(clamp01(light.sunTravel) * math.pi));
    final rim = Path()..moveTo(skyline.first.dx, skyline.first.dy);
    for (final p in skyline.skip(1)) {
      rim.lineTo(p.dx, p.dy);
    }
    if (_turf && cover != null) {
      canvas.drawPath(
        rim,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * .011 * (1.2 - depth)
          ..color = light.lit(Color.lerp(cover, Matter.meadow, .75)!, depth),
      );
    }
    canvas.drawPath(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.8, size.shortestSide * .0028)
        ..color = light.direct.withValues(alpha: low * (1 - depth * .5)),
    );
  }
}
