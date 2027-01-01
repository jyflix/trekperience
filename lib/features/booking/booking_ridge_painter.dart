import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/scenery/ridge.dart';
import '../../core/scenery/scene_spec.dart';
import 'walker_badge.dart';

/// Where the climb runs for a given size.
@immutable
class RidgeShape {
  const RidgeShape(this.size, this.stops);

  final Size size;
  final int stops;

  static const _low = 38.0, _high = 82.0;

  double stopX(int i) => size.width * lerp(.145, .865, i / (stops - 1));

  Offset stop(int i) => Offset(stopX(i), heightAt(stopX(i)));

  /// A place between two stops, [at] in stops.
  Offset along(double at) {
    final x = size.width * lerp(.145, .865, at / (stops - 1));
    return Offset(x, heightAt(x));
  }

  /// The edge of the ridge: level where people stand, steep in between, and a
  /// little down again after the last stop.
  double heightAt(double x) {
    final at = (x / size.width - .145) / .72 * (stops - 1);
    final i = at.floor().clamp(-1, stops - 1);
    double level(int i) => switch (i) {
      < 0 => -.12,
      _ when i >= stops => .86,
      _ => math.pow(i / (stops - 1), .92).toDouble(),
    };
    final t = smoothstep(.16, .84, at - i);
    final h = lerp(level(i), level(i + 1), t);
    final rough = math.sin(x * .19 + 1.4) * .9 + math.sin(x * .071) * 1.3;
    return size.height - _low - h * (_high - _low) + rough * (1 - (2 * t - 1).abs());
  }

  @override
  bool operator ==(Object other) =>
      other is RidgeShape && other.size == size && other.stops == stops;

  @override
  int get hashCode => Object.hash(size, stops);
}

/// Draws the dawn sky, the hills behind, the ridge, its stops and the group.
class BookingRidgePainter extends CustomPainter {
  BookingRidgePainter({
    required this.shape,
    required this.scene,
    required this.at,
    required this.people,
    required this.mule,
    required this.down,
    required this.ground,
    required this.ink,
    required this.faint,
    required this.sun,
    required this.line,
    required this.stone,
  }) : super(repaint: Listenable.merge([at, people, mule, down]));

  final RidgeShape shape;
  final SceneSpec scene;
  final ValueListenable<double> at;
  final ValueListenable<double> people;
  final ValueListenable<double> mule;
  final ValueListenable<bool> down;
  final Color ground;
  final Color ink;
  final Color faint;
  final Color sun;
  final Color line;
  final Color stone;

  static const _tall = 27.0;

  /// The hour of the morning at each stop.
  static double hourAt(double at) => 5.05 + at * .78 + math.max(0, at - 2) * .5;

  @override
  void paint(Canvas canvas, Size size) {
    final here = at.value;
    final light = Light.at(hourAt(here));
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _sky(canvas, size, light, here);
    final far = _Hills.of(scene, size);
    canvas
      ..save()
      ..translate(-here * 7, 0);
    far.back.paint(canvas, light, Matter.rock(scene.rock), fog: .55);
    canvas.translate(-here * 9, 0);
    far.front.paint(canvas, light, Matter.ground(scene.ground), fog: .5);
    canvas.restore();

    final edge = Path()..moveTo(0, shape.heightAt(0));
    for (var x = 4.0; x <= size.width + 4; x += 4) {
      edge.lineTo(x, shape.heightAt(x));
    }
    canvas.drawPath(
      Path.from(edge)
        ..lineTo(size.width + 4, size.height + 1)
        ..lineTo(0, size.height + 1)
        ..close(),
      Paint()..color = ground,
    );
    _trail(canvas, here);
    for (var i = 0; i < shape.stops; i++) {
      _stone(canvas, light, shape.stop(i).translate(7, 0), painted: clamp01(here - i + .0));
    }
    _flag(canvas, light);
    _group(canvas, light, here);
    canvas.restore();
  }

  void _sky(Canvas canvas, Size size, Light light, double here) {
    final horizon = size.height - 42;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, horizon),
          [light.skyTop, light.skyMid, light.skyLow],
          const [0, .58, 1],
        ),
    );
    if (light.night > .06) {
      final n = Noise(scene.seed + 3);
      final star = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFDFBFF).withValues(alpha: light.night * .8);
      canvas.drawPoints(ui.PointMode.points, [
        for (var i = 0; i < 26; i++)
          Offset(n.range(0, size.width), n.range(0, 1) * n.range(.3, 1) * horizon * .62),
      ], star);
    }
    final up = Offset(
      size.width * lerp(.60, .70, here / 3),
      lerp(horizon + 4, horizon * .40, clamp01(here / 3)),
    );
    canvas
      ..drawCircle(
        up,
        74,
        Paint()
          ..shader = ui.Gradient.radial(up, 74, [
            light.skyLow.withValues(alpha: .85),
            light.skyLow.withValues(alpha: 0),
          ]),
      )
      ..drawCircle(up, 10.5, Paint()..color = Color.lerp(light.direct, Colors.white, .55)!);
  }

  /// Dots for the way ahead, a line for the way behind.
  void _trail(Canvas canvas, double here) {
    final from = shape.stopX(0), to = shape.stopX(shape.stops - 1);
    final x = shape.along(here).dx;
    final walked = Path()..moveTo(from, shape.heightAt(from) + 5);
    for (var at = from + 4; at < x; at += 4) {
      walked.lineTo(at, shape.heightAt(at) + 5);
    }
    canvas.drawPath(
      walked,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPoints(
      ui.PointMode.points,
      [
        for (var at = from + 6; at < to; at += 6.5)
          if (at > x + 4) Offset(at, shape.heightAt(at) + 5),
      ],
      Paint()
        ..color = faint
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  /// A milestone. Its cap is painted once they have passed it.
  void _stone(Canvas canvas, Light light, Offset foot, {required double painted}) {
    const w = 13.0, h = 18.0;
    final box = Rect.fromLTWH(foot.dx, foot.dy - h + 3, w, h);
    final shape = RRect.fromRectAndCorners(
      box,
      topLeft: const Radius.circular(w / 2),
      topRight: const Radius.circular(w / 2),
      bottomLeft: const Radius.circular(1.5),
      bottomRight: const Radius.circular(1.5),
    );
    canvas
      ..drawRRect(shape, Paint()..color = light.flat(const Color(0xFFF4F1EA)))
      ..save()
      ..clipRRect(shape)
      ..drawRect(
        Rect.fromLTWH(box.left, box.top, w, h * .46 * clamp01(painted * 3)),
        Paint()..color = sun,
      )
      ..restore();
  }

  /// A small flag on the last stone: that is where the pass is.
  void _flag(Canvas canvas, Light light) {
    final foot = shape.stop(shape.stops - 1).translate(13.5, -14);
    final pole = Paint()
      ..color = light.shaded(Matter.wood)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(foot, foot.translate(0, -17), pole)
      ..drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy - 17)
          ..lineTo(foot.dx + 11, foot.dy - 13)
          ..lineTo(foot.dx, foot.dy - 9)
          ..close(),
        Paint()..color = const Color(0xFFCF3040),
      );
  }

  void _group(Canvas canvas, Light light, double here) {
    final lead = shape.along(here).dx - 8;
    final count = people.value, load = mule.value;
    final back = down.value;
    const gap = 14.0;
    // From the last to the first, so that whoever leads is in front.
    if (load > 0) {
      final x = lead - count * gap - 16 - (1 - load) * (lead - count * gap + 40);
      _mule(canvas, light, Offset(x, shape.heightAt(x) + 1), x * .22, back: back);
    }
    for (var i = math.min(count.ceil(), 8) - 1; i >= 0; i--) {
      final there = clamp01(count - i);
      // Someone new comes up from behind, off the edge of the screen.
      final place = lead - i * gap;
      final x = place - (1 - there) * (place + 30);
      Landmarks.trekker(
        canvas,
        light,
        Offset(x, shape.heightAt(x) + 1),
        _tall,
        x * .26,
        jacket: jacketOf(i),
        pack: load > .5 && i > 0 ? const Color(0xFFE9D9A8) : const Color(0xFFFFC426),
        faceRight: !back,
      );
    }
  }

  void _mule(Canvas canvas, Light light, Offset foot, double stride, {required bool back}) {
    final coat = light.flat(const Color(0xFF6B4A36)), dark = light.flat(const Color(0xFF46301F));
    canvas
      ..save()
      ..translate(foot.dx, foot.dy);
    if (back) canvas.scale(-1, 1);
    final leg = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final (i, x) in const [-8.0, -6.0, 5.0, 7.0].indexed) {
      final swing = math.sin(stride + i * 1.7) * 2.4;
      canvas.drawLine(Offset(x, -10), Offset(x + swing, 0), leg..color = i.isEven ? dark : coat);
    }
    final body = Paint()..color = coat;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-10.5, -18.5, 21, 9.5),
          const Radius.circular(5),
        ),
        body,
      )
      // Neck, head and ears.
      ..drawPath(
        Path()
          ..moveTo(5, -17)
          ..lineTo(13, -25.5)
          ..lineTo(17, -23)
          ..lineTo(10.5, -11)
          ..close(),
        body,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(11.5, -26.5, 9.5, 5),
          const Radius.circular(2.4),
        ),
        body,
      )
      ..drawLine(const Offset(12.5, -26), const Offset(10.8, -31), leg..strokeWidth = 1.9)
      ..drawLine(const Offset(14.5, -26.5), const Offset(14, -31.5), leg)
      ..drawLine(const Offset(-10, -16), const Offset(-13, -9), leg..color = dark)
      // The rucksacks it carries.
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-7.5, -25, 7, 11), const Radius.circular(2.6)),
        Paint()..color = light.lit(const Color(0xFFFFC426)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-1, -24, 7, 10), const Radius.circular(2.6)),
        Paint()..color = light.lit(const Color(0xFFD92F45)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(BookingRidgePainter old) =>
      old.shape != shape ||
      old.scene != scene ||
      old.at != at ||
      old.people != people ||
      old.mule != mule ||
      old.ground != ground ||
      old.ink != ink ||
      old.faint != faint ||
      old.sun != sun ||
      old.line != line ||
      old.stone != stone;
}

/// The two ranges behind the ridge, made once for a size.
class _Hills {
  _Hills._(this.back, this.front);

  final Ridge back;
  final Ridge front;

  static final _made = <(SceneSpec, int, int), _Hills>{};

  static _Hills of(SceneSpec scene, Size size) {
    final key = (scene, size.width.round(), size.height.round());
    if (_made[key] case final hills?) return hills;
    if (_made.length > 3) _made.clear();
    final n = Noise(scene.seed * 7 + 2);
    final base = size.height - 24;
    final sharp = scene.land == Landform.alpine || scene.land == Landform.canyon;
    return _made[key] = _Hills._(
      sharp
          ? Ridge.alpine(
              n,
              size,
              base: base,
              height: 74,
              depth: .8,
              peaks: [
                for (var i = 0; i < 6; i++)
                  (i / 5 + n.range(-.06, .06), n.range(.5, 1), n.range(.14, .24)),
              ],
              snowline: scene.snowline,
            )
          : Ridge.rolling(n, size, base: base, height: 54, depth: .8),
      Ridge.rolling(n, size, base: base, height: 36, depth: .55, waves: 3),
    );
  }
}
