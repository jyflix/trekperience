import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The Moon as it stands in the sky, its bright side turned to the Sun.
///
/// It is drawn about three times as large as it is, as it is in every memory.
void paintMoon(
  Canvas canvas,
  Offset p, {
  required double radius,
  required double lit,
  required double towardsSun,
  double glow = 1,
}) {
  final r = radius;
  final wide = r * (4 + 7 * lit);
  canvas
    ..drawCircle(
      p,
      wide,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFDCE6FF).withValues(alpha: (.10 + .34 * lit) * (.4 + .6 * glow)),
            const Color(0xFFDCE6FF).withValues(alpha: (.03 + .08 * lit) * (.4 + .6 * glow)),
            const Color(0x00DCE6FF),
          ],
          stops: const [0, .4, 1],
        ).createShader(Rect.fromCircle(center: p, radius: wide)),
    )
    // The dark side is not black: the earth shines on it.
    ..drawCircle(p, r, Paint()..color = Color.lerp(const Color(0xFF2A3654), Colors.black, .1)!);

  // The lit side, drawn as if the Sun stood to the right, then turned.
  canvas
    ..save()
    ..translate(p.dx, p.dy)
    ..rotate(towardsSun);
  final bulge = (1 - 2 * lit) * r;
  final face = Path()
    ..moveTo(0, -r)
    ..arcToPoint(Offset(0, r), radius: Radius.circular(r))
    ..arcToPoint(
      Offset(0, -r),
      radius: Radius.elliptical(math.max(.01, bulge.abs()), r),
      clockwise: bulge < 0,
    )
    ..close();
  canvas
    ..drawPath(face, Paint()..color = const Color(0xFFF7F4E6))
    ..restore();
}
