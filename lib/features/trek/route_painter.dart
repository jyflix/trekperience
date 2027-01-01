import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, smoothstep;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/word_cache.dart';
import '../../domain/models/trek.dart';
import 'route_camera.dart';
import 'route_land.dart';
import 'route_marks.dart';
import 'route_sheet.dart';
import 'route_sketch.dart';

/// The map itself, as the camera sees it.
class RoutePainter extends CustomPainter {
  RoutePainter({
    required this.sketch,
    required this.name,
    required this.sheet,
    required this.ink,
    required this.stones,
    required this.camera,
    required this.km,
    required this.drawn,
    required this.layers,
    required this.night,
    required this.sun,
    required this.scaler,
    required this.words,
    this.keepFree,
  }) : super(repaint: Listenable.merge([camera, km, drawn, ...layers.values]));

  final RouteSketch sketch;

  /// What the country is called, in its own letters.
  final String name;

  /// The land, once it has been painted.
  final RouteSheet? sheet;
  final TrailInk ink;
  final List<MapStone> stones;
  final RouteCamera camera;
  final ValueListenable<double> km;

  /// 0 on bare land, 1 when the whole trail has been inked in.
  final Animation<double> drawn;

  /// How much of each layer is there.
  final Map<RouteLayer, Animation<double>> layers;
  final bool night;
  final Color sun;
  final TextScaler scaler;
  final WordCache words;

  /// Where a button lies over the map, so that no name runs under it.
  final Rect? keepFree;

  /// How large a stone is from this height.
  static double stoneScale(double zoom) => (.45 + zoom * .62).clamp(.6, 1.12);

  /// What lies over the map at its head and its foot.
  static const double coveredAbove = 62;

  /// The hill and the height that rides on it.
  static double coveredBelow(double height) => math.min(118, height * .36);

  static const _dark = Color(0xFF14202A);

  /// One and the same paint, or every frame would lay its words out anew.
  Paint get _halo => _halos[night] ??= Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = 4
    ..color = _paper.withValues(alpha: .92);

  static final _halos = <bool, Paint>{};

  Color get _paper => RouteSheet.paper(night: night);
  Color get _ink => night ? const Color(0xFFEFF4F6) : _dark;

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = camera.zoom;
    final walked = km.value;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = _paper)
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(zoom)
      ..translate(-camera.centre.dx, -camera.centre.dy);

    if (sheet case final sheet?) {
      // The land comes up out of the paper before the trail runs over it.
      final there = smoothstep(0, .16, drawn.value);
      _sheet(canvas, sheet.relief, there);
      _water(canvas, sheet.land, layers[RouteLayer.water]!.value * there);
      _sheet(canvas, sheet.lines, layers[RouteLayer.heights]!.value * there);
    }
    _trail(canvas, zoom, walked);
    canvas.restore();

    _places(canvas, size, walked);
  }

  void _sheet(Canvas canvas, List<SheetPart> parts, double alpha) {
    if (alpha <= 0) return;
    for (final (:image, :at) in parts) {
      canvas.drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        at,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.black.withValues(alpha: alpha),
      );
    }
  }

  void _water(Canvas canvas, RouteLand land, double alpha) {
    if (alpha <= 0) return;
    final blue = night ? const Color(0xFF3F7F9E) : const Color(0xFF4FA3BF);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = blue.withValues(alpha: alpha);
    for (final stream in land.streams) {
      canvas.drawPath(stream, pen);
    }
    for (final lake in land.lakes) {
      canvas
        ..drawPath(lake.shore, Paint()..color = blue.withValues(alpha: alpha))
        ..drawPath(
          lake.shore,
          pen
            ..strokeWidth = 1.4
            ..color = Color.lerp(blue, _dark, .35)!.withValues(alpha: alpha),
        );
      pen.color = Colors.white.withValues(alpha: .5 * alpha);
      for (final (dy, half) in const [(-7.0, 7.0), (0.0, 11.0), (7.0, 6.0)]) {
        final mid = lake.at.translate(dy * .6, dy);
        canvas.drawLine(mid.translate(-half, 0), mid.translate(half, 0), pen);
      }
    }
  }

  void _trail(Canvas canvas, double zoom, double walked) {
    // Lines keep a readable weight when the whole sheet is in view.
    final fat = math.max(1.0, .72 / zoom);
    final count = (ink.dashes.length ~/ 4 * drawn.value).floor() * 4;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (count > 0) {
      final line = Float32List.sublistView(ink.dashes, 0, count);
      canvas
        ..drawRawPoints(
          ui.PointMode.lines,
          line,
          pen
            ..strokeWidth = 6.4 * fat
            ..color = _paper.withValues(alpha: .8),
        )
        ..drawRawPoints(
          ui.PointMode.lines,
          line,
          pen
            ..strokeWidth = 2.9 * fat
            ..color = night ? const Color(0xFFFF8A73) : const Color(0xFFB8322A),
        );
    }
    if (walked <= 0) return;
    final done = sketch.pathBetween(0, walked);
    canvas
      ..drawPath(
        done,
        pen
          ..strokeWidth = 7.4 * fat
          ..color = _dark,
      )
      ..drawPath(
        done,
        pen
          ..strokeWidth = 4.2 * fat
          ..color = sun,
      );
  }

  void _places(Canvas canvas, Size size, double walked) {
    final zoom = camera.zoom;
    final taken = <Rect>[];
    final foot = camera.toScreen(sketch.at(walked), size);
    final scale = stoneScale(zoom);
    final view = (Offset.zero & size).inflate(60);

    final shown = <(MapStone, Offset, double)>[];
    for (final stone in stones) {
      final at = camera.toScreen(stone.place.at, size);
      if (!view.contains(at)) continue;
      final layer = stone.layer;
      // Planted as the ink gets to them.
      final reached = stone.place.kms.first / math.max(.01, sketch.plan.km);
      final up =
          smoothstep(reached - .02, reached + .05, drawn.value * 1.08) *
          (layer == null ? 1 : layers[layer]!.value);
      // Milestones stand beside a road, not in it.
      if (up > .01) shown.add((stone, at + stone.aside * scale, up));
    }
    // What is near the walker may say its name first.
    double rank((MapStone, Offset, double) s) =>
        (s.$1.isKey && zoom < .7 ? -1000 : 0) + (s.$2 - foot).distance;
    shown.sort((a, b) => rank(a).compareTo(rank(b)));

    for (final (_, at, up) in shown) {
      taken.add(
        Rect.fromCenter(
          center: at.translate(0, -15 * scale),
          width: 26 * scale,
          height: 32 * scale * up,
        ),
      );
    }
    taken.add(Rect.fromCenter(center: foot.translate(0, -18), width: 24, height: 36));
    if (keepFree case final button?) taken.add(button);

    for (final (i, (stone, at, up)) in shown.indexed) {
      if (zoom < .55 && !stone.isKey && !stone.isNight) continue;
      _name(canvas, size, stone, at, up, scale, taken, i);
    }
    for (final (stone, at, up) in shown.reversed) {
      _stone(canvas, stone, at, scale * up, walked);
    }
    _marks(canvas, size, taken, zoom);
    _title(canvas, size, taken, zoom);
    if (drawn.value >= 1) _walker(canvas, foot, walked);
  }

  void _name(
    Canvas canvas,
    Size size,
    MapStone stone,
    Offset at,
    double up,
    double scale,
    List<Rect> taken,
    int own,
  ) {
    final style = Type.smallStrong.copyWith(height: 1.12);
    final label = words.of(stone.name, style.tint(_ink), scaler: scaler, width: 138);
    final halo = words.of(
      stone.name,
      style.copyWith(foreground: _halo),
      scaler: scaler,
      width: 138,
    );
    final heights = layers[RouteLayer.heights]!.value;
    final small = Type.caption.copyWith(color: _ink.withValues(alpha: .82), fontSize: 11.5);
    final height = words.of(stone.height, small, scaler: scaler);
    final wide = math.max(label.width, height.width);
    final tall = label.height + height.height;
    for (final right in [stone.onRight, !stone.onRight]) {
      final left = right ? at.dx + 17 * scale : at.dx - 17 * scale - wide;
      final box = Rect.fromLTWH(left, at.dy - 15 * scale - tall / 2, wide, tall);
      if (box.left < 6 || box.right > size.width - 6) continue;
      if (box.top < coveredAbove || box.bottom > size.height - coveredBelow(size.height)) continue;
      var free = true;
      for (final (i, other) in taken.indexed) {
        if (i != own && box.overlaps(other)) free = false;
      }
      if (!free) continue;
      taken.add(box);
      if (up < 1) {
        canvas.saveLayer(box.inflate(6), Paint()..color = Colors.black.withValues(alpha: up));
      }
      double x(double width) => right ? left : left + wide - width;
      halo.paint(canvas, Offset(x(label.width), box.top));
      label.paint(canvas, Offset(x(label.width), box.top));
      if (heights > 0) {
        final p = Offset(x(height.width), box.top + label.height);
        final plate = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.dx - 3, p.dy, height.width + 6, height.height),
          const Radius.circular(4),
        );
        canvas
          ..saveLayer(box.inflate(6), Paint()..color = Colors.black.withValues(alpha: heights))
          ..drawRRect(plate, Paint()..color = _paper.withValues(alpha: .7));
        height.paint(canvas, p);
        canvas.restore();
      }
      if (up < 1) canvas.restore();
      return;
    }
  }

  /// A small painted milestone. Its cap is brushed on once the walker has been
  /// there.
  void _stone(Canvas canvas, MapStone stone, Offset at, double scale, double walked) {
    const w = 24.0, h = 30.0;
    final passed = walked >= stone.place.kms.first - .005;
    final box = Rect.fromLTWH(-w / 2, -h + 2, w, h);
    final outline = const StoneBorder(foot: 3).getOuterPath(box);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale)
      ..drawOval(
        const Rect.fromLTRB(-14, -1.5, 14, 5),
        Paint()..color = _dark.withValues(alpha: .28),
      )
      ..drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = _dark,
      )
      ..drawPath(outline, Paint()..color = const Color(0xFFFBFAF5))
      ..save()
      ..clipPath(outline)
      ..drawRect(
        Rect.fromLTWH(box.left, box.top, w, h * .32),
        Paint()..color = passed ? sun : const Color(0xFFB9C4CB),
      )
      ..restore();
    if (stone.place.stop.kind == WaypointKind.bridge) {
      _bridge(canvas, box.center.translate(0, 5));
      canvas.restore();
      return;
    }
    final icon = words.of(
      String.fromCharCode(stone.icon.codePoint),
      TextStyle(
        fontFamily: stone.icon.fontFamily,
        package: stone.icon.fontPackage,
        fontSize: 15,
        height: 1,
        color: _dark,
      ),
    );
    icon.paint(canvas, Offset(-icon.width / 2, box.top + h * .32 + 2.6));
    canvas.restore();
  }

  /// A footbridge hanging between two posts.
  void _bridge(Canvas canvas, Offset mid) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = _dark;
    final left = mid.translate(-7, 0), right = mid.translate(7, 0);
    canvas
      ..drawLine(left.translate(0, -5), left.translate(0, 5), pen)
      ..drawLine(right.translate(0, -5), right.translate(0, 5), pen)
      ..drawLine(left.translate(0, 2), right.translate(0, 2), pen)
      ..drawPath(
        Path()
          ..moveTo(left.dx, left.dy - 4)
          ..quadraticBezierTo(mid.dx, mid.dy + 4.5, right.dx, right.dy - 4),
        pen..strokeWidth = 1.3,
      );
  }

  void _marks(Canvas canvas, Size size, List<Rect> taken, double zoom) {
    final alpha = clamp01((zoom - .5) * 4) * clamp01(drawn.value * 4 - 3);
    if (alpha <= 0) return;
    for (final mark in ink.marks) {
      final at = camera.toScreen(mark.at, size);
      final text = words.of(mark.text, Type.caption.tint(_ink), scaler: scaler);
      final box = Rect.fromCenter(center: at, width: text.width + 12, height: text.height + 5);
      if (!(Offset.zero & size).contains(at) || taken.any(box.overlaps)) continue;
      canvas
        ..saveLayer(box, Paint()..color = Colors.black.withValues(alpha: alpha))
        ..drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(box.height / 2)),
          Paint()..color = _paper.withValues(alpha: .94),
        );
      text.paint(canvas, Offset(at.dx - text.width / 2, at.dy - text.height / 2));
      canvas.restore();
    }
  }

  /// The name of the country, large and pale over the emptiest corner, once it
  /// is seen from high enough.
  void _title(Canvas canvas, Size size, List<Rect> taken, double zoom) {
    final alpha = clamp01(2.4 - zoom * 4) * smoothstep(.5, 1, drawn.value);
    if (name.isEmpty || alpha <= 0) return;
    final text = words.of(
      name,
      Type.hindi(30).tint(_ink.withValues(alpha: night ? .34 : .36)),
      width: size.width * .4,
    );
    const edge = Space.gutter;
    final head = coveredAbove + 10.0;
    final foot = size.height - coveredBelow(size.height) - 4 - text.height;
    final right = size.width - edge - text.width;
    for (final at in [
      Offset(edge, foot),
      Offset(right, head),
      Offset(edge, head),
      Offset(right, foot),
    ]) {
      final box = (at & text.size).inflate(8);
      if (foot < head || taken.any(box.overlaps)) continue;
      canvas.saveLayer(box, Paint()..color = Colors.black.withValues(alpha: alpha));
      text.paint(canvas, at);
      canvas.restore();
      return;
    }
  }

  void _walker(Canvas canvas, Offset foot, double walked) {
    final reach = sketch.plan.km * .012;
    final ahead = sketch.at(walked + reach) - sketch.at(walked - reach);
    canvas.drawOval(
      Rect.fromCenter(center: foot.translate(0, 1), width: 22, height: 7),
      Paint()..color = _dark.withValues(alpha: .35),
    );
    Landmarks.trekker(
      canvas,
      Light.at(10),
      foot,
      38,
      walked / math.max(.1, sketch.plan.km) * 260,
      faceRight: ahead.dx >= 0,
    );
  }

  @override
  bool shouldRepaint(RoutePainter old) =>
      old.sketch != sketch ||
      old.sheet != sheet ||
      old.stones != stones ||
      old.night != night ||
      old.sun != sun ||
      old.scaler != scaler ||
      old.keepFree != keepFree;
}
