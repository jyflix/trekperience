import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/type.dart';
import '../../core/ui/word_cache.dart';
import 'climb_shape.dart';
import 'sky_bar.dart' show SkyBelow;

/// Where the reader is on the walk.
typedef WalkSpot = ({
  /// Index of the day at the walker.
  int day,

  /// Kilometres walked.
  double km,

  /// How much of the whole walk has been read, 0 to 1.
  double read,
});

/// The hour the strip paints: dawn when the walk begins, dark when it ends.
double climbHour(double read) => lerp(6.3, 20.8, read);

/// The sky at the very top of the strip.
Color skyAbove(Light light, Color page, double near) => Color.lerp(page, light.skyTop, near)!;

/// White or ink, whichever can be read over the upper half of the strip.
Color inkOver(Light light, Color page, double near) {
  final sky = Color.lerp(skyAbove(light, page, near), light.skyMid, .4)!;
  return sky.computeLuminance() < .36 ? Colors.white : const Color(0xFF0E1D26);
}

/// The whole climb under a sky that goes from morning to night, with the day
/// being read lit up and a walker on it.
class ClimbPainter extends CustomPainter {
  ClimbPainter({
    required this.shape,
    required this.spot,
    required this.docked,
    required this.rise,
    required this.scene,
    required this.sun,
    required this.onSun,
    required this.topLabel,
    required this.readout,
    required this.scaler,
    required this.page,
    required this.words,
  }) : super(repaint: Listenable.merge([spot, docked]));

  final ClimbShape shape;
  final ValueListenable<WalkSpot> spot;

  /// 1 when it rests under the bar, whose sky it goes on with. Before that its
  /// sky comes up out of the page.
  final ValueListenable<SkyBelow> docked;

  /// 0 before the hill has come up, 1 once it stands.
  final double rise;
  final SceneSpec scene;
  final Color sun;
  final Color onSun;

  /// The highest point, in words.
  final String topLabel;

  /// Where the height being read stands. Nothing may be written there.
  final Rect readout;
  final TextScaler scaler;

  /// The colour of the page around it.
  final Color page;
  final WordCache words;

  @override
  void paint(Canvas canvas, Size size) {
    final at = spot.value;
    final light = Light.at(climbHour(at.read));
    final plan = shape.plan;
    final w = size.width;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [skyAbove(light, page, docked.value.near), light.skyMid, light.skyLow],
          stops: const [0, .5, .92],
        ).createShader(Offset.zero & size),
    );
    _stars(canvas, size, light);
    _sunOrMoon(canvas, size, light);

    canvas
      ..save()
      ..translate(0, shape.base)
      ..scale(1, clamp01(rise))
      ..translate(0, -shape.base)
      ..drawPath(shape.far, Paint()..color = light.flat(Matter.rock(scene.rock), .72));

    final soil = Matter.ground(scene.ground);
    canvas.drawPath(
      shape.hill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light.flat(soil, .12), light.shaded(soil, .05)],
        ).createShader(Rect.fromLTRB(0, size.height * .3, w, size.height)),
    );

    final today = plan.days.isEmpty ? null : plan.days[at.day];
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      shape.line,
      pen
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: .85),
    );
    if (today != null && today.isOnFoot) {
      final from = shape.x(today.fromKm), to = shape.x(today.toKm);
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(from, 0, to, size.height))
        ..drawPath(shape.hill, Paint()..color = sun.withValues(alpha: .34))
        ..restore()
        ..save()
        ..clipRect(Rect.fromLTRB(from - 2, 0, to + 2, size.height))
        ..drawPath(
          shape.line,
          pen
            ..strokeWidth = 6.5
            ..color = const Color(0xFF14202A),
        )
        ..drawPath(
          shape.line,
          pen
            ..strokeWidth = 3.6
            ..color = sun,
        )
        ..restore();
    }

    for (final day in plan.days) {
      if (!day.isLast && day.isOnFoot) _stone(canvas, light, shape.at(day.toKm), at.km >= day.toKm);
    }
    _flag(canvas, light, size, shape.at(at.km));
    Landmarks.trekker(canvas, light, shape.at(at.km), 27, at.km * 14);
    canvas.restore();

    _numbers(canvas, size, light, at.day);
  }

  void _stars(Canvas canvas, Size size, Light light) {
    if (light.night < .3) return;
    final dot = Paint()..color = Colors.white.withValues(alpha: (light.night - .3) * .9);
    for (var i = 0; i < 34; i++) {
      // Spread by the golden ratio, which never lines up.
      final u = (i * .6180339887) % 1, v = (i * .7548776662) % 1;
      canvas.drawCircle(
        Offset(u * size.width, v * v * size.height * .6 + 4),
        .5 + (i % 3) * .3,
        dot,
      );
    }
  }

  void _sunOrMoon(Canvas canvas, Size size, Light light) {
    final day = light.sunUp;
    if (!day && light.moonTravel < 0) return;
    const halo = 34.0;
    final high = light.body(Size(size.width, shape.base), shape.base, sun: day);
    // Low enough for its glow to stay inside the strip.
    final p = Offset(high.dx, lerp(halo + 2, shape.base, clamp01(high.dy / shape.base)));
    if (day) {
      canvas.drawCircle(
        p,
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [light.direct.withValues(alpha: .5), light.direct.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: p, radius: halo)),
      );
    }
    canvas.drawCircle(
      p,
      day ? 8 : 6,
      Paint()..color = day ? const Color(0xFFFFF3CF) : const Color(0xFFF7F4E6),
    );
  }

  /// A small milestone where a day ends. Its cap is painted once the walker
  /// has passed it.
  void _stone(Canvas canvas, Light light, Offset foot, bool passed) {
    const w = 8.0, h = 11.0;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(foot.dx - w / 2, foot.dy - h + 1, w, h),
      topLeft: const Radius.circular(w / 2),
      topRight: const Radius.circular(w / 2),
      bottomLeft: const Radius.circular(1),
      bottomRight: const Radius.circular(1),
    );
    canvas
      ..drawRRect(body.inflate(1.3), Paint()..color = const Color(0xFF14202A))
      ..drawRRect(body, Paint()..color = light.lit(const Color(0xFFFBFAF5)))
      ..save()
      ..clipRRect(body)
      ..drawRect(
        Rect.fromLTWH(body.left, body.top, w, h * .46),
        Paint()..color = passed ? sun : light.flat(const Color(0xFFB9C4CB)),
      )
      ..restore();
  }

  void _flag(Canvas canvas, Light light, Size size, Offset walker) {
    final top = shape.plan.top;
    if (top == null) return;
    final s = shape.at(top.km);
    final ink = inkOver(light, page, docked.value.near);
    canvas
      ..drawLine(
        s,
        s.translate(0, -18),
        Paint()
          ..color = ink
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      )
      ..drawPath(
        Path()
          ..moveTo(s.dx, s.dy - 19)
          ..lineTo(s.dx + 12, s.dy - 14.8)
          ..lineTo(s.dx, s.dy - 10.6)
          ..close(),
        Paint()..color = sun,
      );
    final label = words.of(topLabel, Type.caption.copyWith(color: ink), scaler: scaler);
    for (final left in [s.dx + 15, s.dx - 8 - label.width]) {
      final place = Rect.fromLTWH(left, s.dy - 24, label.width, label.height);
      if (left < 8 || place.right > size.width - 8 || place.overlaps(readout)) continue;
      // It steps aside for the walker.
      final gap = math.max(place.left - walker.dx, walker.dx - place.right);
      final shown = walker.dy - 27 > place.bottom ? 1.0 : clamp01((gap - 10) / 14);
      if (shown <= 0) return;
      canvas.saveLayer(place, Paint()..color = Colors.white.withValues(alpha: shown));
      label.paint(canvas, place.topLeft);
      canvas.restore();
      return;
    }
  }

  /// The days, written on the ground they cover.
  void _numbers(Canvas canvas, Size size, Light light, int now) {
    final y = shape.base + 2;
    final ground = light.shaded(Matter.ground(scene.ground), .05);
    final ink = ground.computeLuminance() > .36 ? const Color(0xFF14202A) : Colors.white;
    final days = shape.plan.days;
    double centre(int i) => shape.x((days[i].fromKm + days[i].toKm) / 2);
    final nowX = days.isEmpty ? 0.0 : centre(now);
    var last = double.negativeInfinity;
    for (var i = 0; i < days.length; i++) {
      final x = centre(i);
      final isNow = i == now;
      if (!isNow && (x - last < 17 || (x - nowX).abs() < 19)) continue;
      last = x;
      if (isNow) canvas.drawCircle(Offset(x, y), 10.5, Paint()..color = sun);
      final number = words.of(
        '${days[i].plan.day}',
        Type.smallStrong.copyWith(color: isNow ? onSun : ink),
        scaler: scaler,
      );
      number.paint(canvas, Offset(x - number.width / 2, y - number.height / 2));
    }
  }

  @override
  bool shouldRepaint(ClimbPainter old) =>
      old.shape != shape ||
      old.rise != rise ||
      old.scene != scene ||
      old.sun != sun ||
      old.topLabel != topLabel ||
      old.readout != readout ||
      old.page != page ||
      old.scaler != scaler;
}
