import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../common/stamp_style.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;

/// What happens when a stamp is struck, as shares of one run: the stamper
/// comes down, hits, stays a moment, is lifted off, and the ink dries.
abstract final class Strike {
  static const duration = Duration(milliseconds: 2500);

  /// The moment it hits.
  static const hit = .2;
  static const _lift = .30, _away = .56;

  /// Height of the stamper over the page, 1 at its highest.
  static double heightAt(double t) {
    if (t < hit) return 1 - Curves.easeInCubic.transform(t / hit);
    if (t < _lift) return 0;
    return Curves.easeInOutCubic.transform(clamp01((t - _lift) / (_away - _lift)));
  }

  static double stamperOpacityAt(double t) =>
      clamp01(t / .05) * (1 - clamp01((t - _lift - .1) / (_away - _lift - .1)));

  /// 1 while the ink is fresh, 0 when it is dry.
  static double wetAt(double t) =>
      t < hit ? 0 : 1 - Motion.cross.transform(clamp01((t - _lift) / (1 - _lift)));

  static bool hasHit(double t) => t >= hit;

  /// How the book jumps: a push down and a shiver that dies out.
  static ({Offset shift, double turn, double scale}) shakeAt(double t) {
    final since = (t - hit) / (1 - hit) * 12;
    if (since <= 0) return (shift: Offset.zero, turn: 0, scale: 1);
    final left = math.exp(-since * 1.15);
    return (
      shift: Offset(math.sin(since * 7.5) * 3.2, math.cos(since * 6.2) * 4.6) * left,
      turn: math.sin(since * 6.4) * .011 * left,
      scale: 1 - .018 * left * math.cos(since * 3),
    );
  }
}

/// A rubber stamp with a wooden handle, seen from above and a little in front.
/// The canvas is set to the box of its stamp; [height] is 1 when it is well
/// clear of the page and 0 when it touches.
void paintStamper(
  Canvas canvas,
  StampStyle style, {
  required double height,
  required double opacity,
}) => canvas.faded(
  opacity,
  const Rect.fromLTWH(-160, -420, 520, 700),
  () => _stamper(canvas, style, height),
);

void _stamper(Canvas canvas, StampStyle style, double height) {
  // It leans towards whoever holds it, so higher also means further up.
  final up = Offset(26 * height, -150 * height);
  final grow = lerp(1.05, 1.34, height);
  final shape = style.outline;

  void at(Offset shift, double scale, void Function() draw) {
    canvas
      ..save()
      ..translate(100 + shift.dx, 100 + shift.dy)
      ..scale(scale)
      ..translate(-100, -100);
    draw();
    canvas.restore();
  }

  // The shadow stays on the page and sharpens as the block comes down.
  at(
    Offset(-20 * height, 34 * height),
    lerp(1.04, 1.12, height),
    () => canvas.drawPath(
      shape,
      Paint()
        ..color = const Color(0xFF1B140A).withValues(alpha: lerp(.5, .2, height))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, lerp(3, 20, height)),
    ),
  );

  const thick = 9;
  for (var i = 0; i <= thick; i++) {
    final isRubber = i < 3;
    at(
      up + Offset(0, -2.4 * i),
      grow,
      () => canvas.drawPath(
        shape,
        Paint()
          ..color = isRubber
              ? Color.lerp(style.ink, Colors.black, .35)!
              : Color.lerp(const Color(0xFF6E4320), const Color(0xFF93602F), i / thick)!,
      ),
    );
  }
  final top = up + const Offset(0, -2.4 * thick);
  at(top, grow * .955, () => canvas.drawPath(shape, Paint()..color = const Color(0xFFB98046)));

  // The handle: a neck and a turned knob.
  for (var i = 0; i < 18; i++) {
    final rise = i / 17;
    final radius = lerp(25, 19, math.sin(rise * math.pi));
    at(
      top + Offset(1.2 * i * (.3 + height), -3.4 * i),
      grow,
      () => canvas.drawOval(
        Rect.fromCenter(center: const Offset(100, 100), width: radius * 2, height: radius * 1.7),
        Paint()..color = Color.lerp(const Color(0xFF7A4A22), const Color(0xFF9C6632), rise)!,
      ),
    );
  }
  final knob = top + Offset(1.2 * 18 * (.3 + height), -3.4 * 18 - 16);
  at(knob, grow, () {
    final ball = Rect.fromCenter(center: const Offset(100, 100), width: 76, height: 66);
    canvas
      ..drawOval(ball.translate(0, 5), Paint()..color = const Color(0xFF7A4A22))
      ..drawOval(ball, Paint()..color = const Color(0xFFC88C4E))
      ..drawOval(
        Rect.fromLTWH(ball.left + 14, ball.top + 10, 28, 18),
        Paint()..color = const Color(0xFFE6B57D),
      );
  });
}
