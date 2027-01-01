import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import 'route_land.dart';

/// A picture, and where on the paper it lies.
typedef SheetPart = ({ui.Image image, Rect at});

/// The paper of the route map: the lie of the land in one picture, the lines
/// of equal height in another, so that those can be taken away.
///
/// Painted once, sharp along the trail and coarse for the rest, which is only
/// seen from afar. The camera then only moves the pictures about.
class RouteSheet {
  RouteSheet._(this.land, this.relief, this.lines, this.interval);

  factory RouteSheet.paint(RouteLand land, {required bool night, required bool feet}) {
    final near = land.sketch.bounds, far = land.bounds;
    // Sharp on any phone, and never larger than a phone can hold.
    final sharp = math.min(2.4, 3000 / near.longestSide);
    final coarse = math.min(1.0, 1700 / far.longestSide);
    final interval = intervalFor(land.high - land.low, feet: feet);

    SheetPart picture(Rect bounds, double scale, void Function(Canvas canvas) paint) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..scale(scale)
        ..translate(-bounds.left, -bounds.top);
      paint(canvas);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(
        (bounds.width * scale).ceil(),
        (bounds.height * scale).ceil(),
      );
      picture.dispose();
      return (image: image, at: bounds);
    }

    final painter = _SheetPainter(land, night: night, feet: feet, interval: interval);
    return RouteSheet._(
      land,
      [
        picture(far, coarse, (canvas) => painter.relief(canvas, isNear: false)),
        picture(near, math.min(1.6, sharp), (canvas) => painter.relief(canvas, isNear: true)),
      ],
      [
        picture(far, coarse, (canvas) => painter.lines(canvas, isNear: false)),
        picture(near, sharp, (canvas) => painter.lines(canvas, isNear: true)),
      ],
      interval,
    );
  }

  final RouteLand land;
  final List<SheetPart> relief;
  final List<SheetPart> lines;

  /// Metres between two lines.
  final double interval;

  /// A step that gives about a dozen and a half lines, in round numbers of the
  /// unit they are read in.
  static double intervalFor(double span, {required bool feet}) {
    final unit = feet ? 1 / Format.metresToFeet : 1.0;
    for (final step in const [5, 10, 20, 50, 100, 200, 500]) {
      if (span / (step * unit) <= 26) return step * unit;
    }
    return 1000 * unit;
  }

  static Color paper({required bool night}) =>
      night ? const Color(0xFF14212B) : const Color(0xFFF5F0E3);

  void dispose() {
    for (final part in [...relief, ...lines]) {
      part.image.dispose();
    }
  }
}

class _SheetPainter {
  _SheetPainter(this.land, {required this.night, required this.feet, required this.interval})
    : light = Light.at(night ? 20.4 : 9.6);

  final RouteLand land;
  final bool night;
  final bool feet;
  final double interval;
  final Light light;

  SceneSpec get scene => land.trek.scene;

  /// The sharp part goes over the coarse one and fades into it at its edges.
  void relief(Canvas canvas, {required bool isNear}) {
    canvas.drawVertices(_ground(isNear: isNear), BlendMode.dst, Paint());
    _plants(canvas, isNear: isNear);
  }

  ui.Vertices _ground({required bool isNear}) {
    final cols = land.cols, rows = land.rows;
    final at = Float32List(cols * rows * 2);
    final colors = Int32List(cols * rows);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final i = r * cols + c;
        final p = land.point(c, r);
        at[i * 2] = p.dx;
        at[i * 2 + 1] = p.dy;
        final there = isNear ? _nearness(p) : 1.0;
        if (there > 0) colors[i] = _colourAt(c, r).withValues(alpha: there).toARGB32();
      }
    }
    final order = Uint16List((cols - 1) * (rows - 1) * 6);
    var n = 0;
    for (var r = 0; r < rows - 1; r++) {
      for (var c = 0; c < cols - 1; c++) {
        final i = r * cols + c;
        for (final corner in [i, i + 1, i + cols, i + 1, i + cols + 1, i + cols]) {
          order[n++] = corner;
        }
      }
    }
    return ui.Vertices.raw(ui.VertexMode.triangles, at, colors: colors, indices: order);
  }

  late final _paper = RouteSheet.paper(night: night);
  late final _earth = Matter.ground(scene.ground);
  late final _rock = Color.lerp(Matter.rock(scene.rock), Matter.sand, .3)!;

  Color _colourAt(int c, int r) {
    final cols = land.cols, rows = land.rows;
    double h(int c, int r) => land.heights[r.clamp(0, rows - 1) * cols + c.clamp(0, cols - 1)];
    final here = h(c, r);
    if (land.sea != 0 && here < 0) {
      final deep = clamp01(-here / 60);
      return Color.lerp(
        _paper,
        light.flat(Color.lerp(Matter.lake, Matter.sea, deep)!),
        lerp(.45, .8, deep),
      )!;
    }
    final u = (here - land.low) / math.max(1, land.high - land.low);
    var matter = Color.lerp(_earth, _rock, smoothstep(.25, .85, u))!;
    if (scene.snowline > 0) {
      matter = Color.lerp(
        matter,
        Matter.snow,
        smoothstep(1.02 - scene.snowline * .5, 1.16 - scene.snowline * .4, u),
      )!;
    }
    // Lit from the top left, as maps have always been.
    final dx = h(c + 1, r) - h(c - 1, r), dy = h(c, r + 1) - h(c, r - 1);
    final steep = 9.0 / math.max(60, land.high - land.low);
    final tilt = clamp01(.5 - (dx * .7 + dy) * steep);
    return Color.lerp(
      _paper,
      Color.lerp(light.shaded(matter), light.lit(matter), tilt)!,
      lerp(.82, .5, tilt) * (night ? .9 : 1),
    )!;
  }

  /// 1 along the trail, 0 where only the coarse picture is.
  double _nearness(Offset p) {
    final b = land.sketch.bounds;
    final edge = [p.dx - b.left, b.right - p.dx, p.dy - b.top, b.bottom - p.dy].reduce(math.min);
    return smoothstep(6, 96, edge);
  }

  void _plants(Canvas canvas, {required bool isNear}) {
    final flora = scene.flora;
    if (flora == Flora.none) return;
    final noise = Noise(scene.seed + 11);
    final green = switch (flora) {
      Flora.conifer => Matter.conifer,
      Flora.bamboo => Matter.bamboo,
      _ => Matter.broadleaf,
    };
    final fill = Paint()..color = Color.lerp(_paper, light.flat(green), night ? .8 : .62)!;
    final bloom = Paint()..color = Color.lerp(_paper, light.flat(Matter.buransh), .75)!;
    final bounds = land.bounds;
    for (var y = bounds.top + 12; y < bounds.bottom; y += 27) {
      for (var x = bounds.left + 8; x < bounds.right; x += 27) {
        final p = Offset(x + noise.range(-9, 9), y + noise.range(-8, 8));
        final grove = noise.layered(p.dx / 110 + 40 + (p.dy / 90).floor() * 3.1, octaves: 2);
        final size = noise.range(.8, 1.25);
        final h = land.heightAt(p);
        final u = (h - land.low) / math.max(1, land.high - land.low);
        // No forest stands above about 3,600 m in the Himalaya, and none in
        // the water or on the path.
        if (h < 2 || h > 3600 || u > .72 || grove < .46 || land.awayAt(p) < 20) continue;
        // Each tree stands in one of the two pictures.
        if (_nearness(p) < .55 == isNear) continue;
        if (land.lakes.any((lake) => (lake.at - p).distance < lake.radius + 10)) continue;
        if (flora == Flora.conifer) {
          for (final (drop, half) in const [(0.0, 3.4), (3.6, 4.6), (7.4, 5.6)]) {
            canvas.drawPath(
              Path()
                ..moveTo(p.dx, p.dy + (drop - 11) * size)
                ..lineTo(p.dx + half * size, p.dy + (drop - 5) * size)
                ..lineTo(p.dx - half * size, p.dy + (drop - 5) * size)
                ..close(),
              fill,
            );
          }
        } else {
          canvas
            ..drawRect(Rect.fromLTWH(p.dx - .8, p.dy - 4, 1.6, 6 * size), fill)
            ..drawCircle(p.translate(0, -6 * size), 5 * size, fill)
            ..drawCircle(p.translate(4 * size, -3.5 * size), 3.4 * size, fill)
            ..drawCircle(p.translate(-4 * size, -3.5 * size), 3.4 * size, fill);
          if (flora == Flora.rhododendron || flora == Flora.blossom) {
            canvas
              ..drawCircle(p.translate(1.8, -7 * size), 1.3, bloom)
              ..drawCircle(p.translate(-2.4, -4.4 * size), 1.3, bloom);
          }
        }
      }
    }
  }

  void lines(Canvas canvas, {required bool isNear}) {
    canvas.saveLayer(null, Paint());
    _contours(canvas);
    // Where the sharp lines are, there are no coarse ones under them.
    if (!isNear) canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstOut);
    _fadeAtEdges(canvas, fill: !isNear);
    if (!isNear) canvas.restore();
    canvas.restore();
  }

  void _fadeAtEdges(Canvas canvas, {required bool fill}) {
    final b = land.sketch.bounds;
    if (fill) canvas.drawRect(b, Paint());
    for (final (from, to) in [
      (b.topLeft, b.topLeft.translate(96, 0)),
      (b.topRight, b.topRight.translate(-96, 0)),
      (b.topLeft, b.topLeft.translate(0, 96)),
      (b.bottomLeft, b.bottomLeft.translate(0, -96)),
    ]) {
      canvas.drawRect(
        b,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(from, to, const [Color(0x00000000), Color(0xFF000000)]),
      );
    }
  }

  late final _contourLines = [
    for (final contour in land.contours(interval))
      (contour, smooth(contour.line, closed: contour.closed)),
  ];

  void _contours(Canvas canvas) {
    final ink = night ? const Color(0xFFC9AE86) : const Color(0xFF7A5630);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final written = <Rect>[];
    for (final (contour, line) in _contourLines) {
      final isShore = contour.height < 1;
      final step = (contour.height / interval).round();
      final isMain = step % 5 == 0;
      canvas.drawPath(
        line,
        pen
          ..strokeWidth = isShore
              ? 1.6
              : isMain
              ? 1.3
              : .7
          ..color = ink.withValues(alpha: (isMain ? .62 : .36) * (night ? .75 : 1)),
      );
      if (isMain && !isShore && contour.line.length > 26) {
        _write(canvas, contour, step * interval, ink, written);
      }
    }
  }

  /// The height, written along its own line where that runs straightest.
  void _write(Canvas canvas, Contour contour, double height, Color ink, List<Rect> written) {
    final label = TextPainter(
      text: TextSpan(
        text: Format.count(Format.altitudeValue(height, feet: feet)),
        style: Type.caption.copyWith(color: ink, fontSize: 10.5),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final line = contour.line;
    var wrote = 0;
    for (var i = 8; i < line.length - 8 && wrote < 3; i += 6) {
      final a = line[i - 3], b = line[i + 3], mid = line[i];
      final bend = ((a + b) / 2 - mid).distance;
      final box = Rect.fromCenter(center: mid, width: label.width + 70, height: 70);
      if (bend > 2.6 || land.awayAt(mid) < 30 || written.any(box.overlaps)) continue;
      if (!land.bounds.deflate(20).contains(mid)) continue;
      written.add(box);
      wrote++;
      var turn = (b - a).direction;
      if (turn.abs() > math.pi / 2) turn += math.pi;
      canvas
        ..save()
        ..translate(mid.dx, mid.dy)
        ..rotate(turn)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: label.width + 6, height: 11),
            const Radius.circular(5),
          ),
          Paint()
            ..color = Color.lerp(
              _paper,
              _colourAt(
                ((mid.dx - land.bounds.left) / land.cell).round(),
                ((mid.dy - land.bounds.top) / land.cell).round(),
              ),
              .7,
            )!.withValues(alpha: .9),
        );
      label.paint(canvas, Offset(-label.width / 2, -label.height / 2));
      canvas.restore();
      i += 60;
    }
    label.dispose();
  }
}
