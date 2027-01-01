import 'dart:math' as math;
import 'dart:ui';

import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show Noise, lerp;

/// A skyline that closes on itself after a full turn. It is a drawing, the same
/// for everybody, and only there to make the turning felt.
class Panorama {
  Panorama({required this.width, required this.height});

  /// Of the whole way round.
  final double width;

  /// Of the highest peak over the horizon.
  final double height;

  Picture? _picture;
  double? _hour;
  Color? _ground;

  /// Below this the page begins.
  static const _foot = 30.0;

  /// Drawn once for an hour and a theme, then only slid along.
  Picture picture(Light light, Color ground) {
    if (_picture == null || _hour != light.hour || _ground != ground) {
      _picture?.dispose();
      final recorder = PictureRecorder();
      _draw(Canvas(recorder), light, ground);
      _picture = recorder.endRecording();
      _hour = light.hour;
      _ground = ground;
    }
    return _picture!;
  }

  void dispose() => _picture?.dispose();

  void _draw(Canvas canvas, Light light, Color ground) {
    // Hard edges: soft ones would let the hills shine through at the seam.
    canvas.clipRect(Rect.fromLTRB(-1, -height * 2, width + 1, _foot), doAntiAlias: false);
    final random = Noise(29);
    const peaks = 17;
    final order = List.generate(peaks, (i) => i)
      ..sort((a, b) => (a * 7 % peaks).compareTo(b * 7 % peaks));
    final shapes = [
      for (var i = 0; i < peaks; i++)
        (
          x: (i + random.range(.15, .85)) / peaks * width,
          high: height * random.range(.5, 1),
          left: random.range(.9, 1.5),
          right: random.range(.9, 1.5),
          bend: random.range(-.16, .16),
        ),
    ];
    for (final i in order) {
      final peak = shapes[i];
      // Across the seam a peak stands on both sides.
      for (final shift in [-width, 0.0, width]) {
        _peak(
          canvas,
          light,
          Offset(peak.x + shift, 14 - peak.high),
          high: peak.high,
          left: peak.high * peak.left,
          right: peak.high * peak.right,
          bend: peak.bend,
          snow: peak.high > height * .62,
        );
      }
    }
    _hills(canvas, 7, 11, height * .36, _foot - 6, light.flat(const Color(0xFF4F7058), .22));
    _hills(canvas, 19, 6, height * .14, _foot, ground);
  }

  void _peak(
    Canvas canvas,
    Light light,
    Offset top, {
    required double high,
    required double left,
    required double right,
    required double bend,
    required bool snow,
  }) {
    const rock = Color(0xFF8C98A8), white = Color(0xFFF6F9FC);
    final foot = top.dy + high + 8;
    // The crest runs down towards the eye, a little crooked.
    final crest = [
      top,
      top + Offset(high * (bend + .05), high * .22),
      top + Offset(high * (bend - .08), high * .46),
      top + Offset(high * (bend + .1), high * .74),
      Offset(top.dx + high * bend, foot),
    ];
    final a = Offset(top.dx - left, foot), b = Offset(top.dx + right, foot);
    canvas
      ..drawPath(Path()..addPolygon([top, a, b], true), Paint()..color = light.lit(rock, .42))
      ..drawPath(Path()..addPolygon([...crest, b], true), Paint()..color = light.shaded(rock, .42));
    if (!snow) return;
    final l = Offset.lerp(top, a, .36)!, r = Offset.lerp(top, b, .34)!;
    final edge = [
      l,
      Offset.lerp(l, r, .18)! + Offset(0, high * .09),
      Offset.lerp(l, r, .32)! - Offset(0, high * .05),
      Offset.lerp(l, r, .5)! + Offset(0, high * .11),
    ];
    final far = [
      edge.last,
      Offset.lerp(l, r, .68)! - Offset(0, high * .03),
      Offset.lerp(l, r, .84)! + Offset(0, high * .08),
      r,
    ];
    canvas
      ..drawPath(Path()..addPolygon([top, ...edge], true), Paint()..color = light.lit(white, .2))
      ..drawPath(Path()..addPolygon([top, ...far], true), Paint()..color = light.shaded(white, .2));
  }

  /// Rounded, and the same height at both ends of the way round.
  void _hills(Canvas canvas, int seed, int count, double high, double foot, Color color) {
    final noise = Noise(seed);
    final path = Path()..moveTo(-2, foot);
    final steps = (width / 4).ceil();
    for (var i = 0; i <= steps; i++) {
      final u = i / steps;
      final here = noise.layered(u * count, octaves: 3);
      final before = noise.layered((u - 1) * count, octaves: 3);
      final y = lerp(here, before, math.max(0, (u - .88) / .12));
      if (i == 0) path.lineTo(-2, 14 - high * y);
      path.lineTo(u * width, 14 - high * y);
      // Past the seam, so that two rounds side by side show no joint.
      if (i == steps) path.lineTo(width + 2, 14 - high * y);
    }
    canvas.drawPath(
      path
        ..lineTo(width + 2, foot)
        ..close(),
      Paint()..color = color,
    );
  }
}
