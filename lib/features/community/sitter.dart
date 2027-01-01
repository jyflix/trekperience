import 'dart:math' as math;
import 'dart:ui';

import '../../core/scenery/noise.dart' show clamp01, lerp;

/// Someone sitting by the fire, seen from the side, looking right.
///
/// Drawn one unit high, feet on the ground at the origin's height. The light
/// comes from the fire, so the front of them is warm and the back is night.
class Sitter {
  const Sitter({required this.cap, required this.coat, this.mug = false});

  /// Coats people actually wear up there.
  static const coats = [
    Color(0xFF2E8C96),
    Color(0xFFD8452F),
    Color(0xFF6474CC),
    Color(0xFF4C9A62),
    Color(0xFFB5548A),
    Color(0xFFD9922B),
  ];

  final Color cap;
  final Color coat;
  final bool mug;

  static const _skin = Color(0xFFA9714D);

  // What moonlight and firelight leave of a colour.
  static const _moon = (.36, .42, .62);
  static const _flame = (1.10, .86, .60);

  void paint(Canvas canvas, {required double warmth, required double time}) {
    final breathe = math.sin(time * 1.5) * .008;
    final nod = math.sin(time * .8) * .05;
    // Front and back of anything: what the fire reaches and what it does not.
    Color near(Color c) => _under(c, clamp01(warmth) * .92 + .08);
    Color far(Color c) => _under(c, warmth * .12);

    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const trousers = Color(0xFF3C4C63);
    // The far leg, then the near one: knees up, feet to the fire.
    canvas
      ..drawPath(
        Path()
          ..moveTo(-.10, -.10)
          ..lineTo(.27, -.34)
          ..lineTo(.42, -.045),
        stroke(far(trousers), .135),
      )
      ..drawPath(
        Path()
          ..moveTo(-.12, -.08)
          ..lineTo(.21, -.37)
          ..lineTo(.34, -.05),
        stroke(near(trousers), .145),
      )
      ..drawLine(
        const Offset(.33, -.035),
        const Offset(.44, -.03),
        stroke(near(const Color(0xFF6E4A34)), .075),
      );

    // Coat, leaning in.
    final back = Path()
      ..moveTo(-.29, -.02)
      ..cubicTo(-.33, -.30, -.25, -.58, -.06, -.67 + breathe)
      ..cubicTo(.06, -.70 + breathe, .13, -.60, .13, -.46)
      ..cubicTo(.13, -.28, .08, -.10, .04, 0)
      ..lineTo(-.26, 0)
      ..close();
    canvas
      ..drawPath(back, Paint()..color = far(coat))
      ..save()
      ..clipPath(back)
      ..drawPath(
        Path()
          ..moveTo(-.10, -.75)
          ..cubicTo(-.12, -.45, -.06, -.20, -.12, .05)
          ..lineTo(.30, .05)
          ..lineTo(.30, -.75)
          ..close(),
        Paint()..color = near(coat),
      )
      ..restore();

    // Arms round the knees, or a mug held up to the warmth.
    final hand = mug ? Offset(.27, -.50 + breathe) : const Offset(.25, -.36);
    canvas
      ..drawPath(
        Path()
          ..moveTo(-.04, -.55 + breathe)
          ..quadraticBezierTo(.06, mug ? -.34 : -.30, hand.dx, hand.dy),
        stroke(Color.lerp(near(coat), const Color(0xFF000000), .10)!, .105),
      )
      ..drawCircle(hand, .048, Paint()..color = near(_skin));
    if (mug) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: hand.translate(.045, -.035), width: .085, height: .10),
          const Radius.circular(.016),
        ),
        Paint()..color = near(const Color(0xFFDDE4EA)),
      );
    }

    canvas
      ..save()
      ..translate(.035, -.69 + breathe)
      ..rotate(nod)
      ..translate(0, -.11);
    final face = Rect.fromCircle(center: Offset.zero, radius: .118);
    final head = Path()..addOval(face);
    canvas
      ..drawPath(head, Paint()..color = far(_skin))
      ..save()
      ..clipPath(head)
      ..drawOval(face.translate(.07, .015), Paint()..color = near(_skin))
      ..restore();
    // The cap of their role, pulled over the ears.
    final wool = Path()
      ..moveTo(-.135, .012)
      ..cubicTo(-.15, -.17, .05, -.20, .115, -.055)
      ..lineTo(.118, -.012)
      ..close();
    canvas
      ..drawPath(wool, Paint()..color = far(cap))
      ..save()
      ..clipPath(wool)
      ..drawOval(
        Rect.fromCenter(center: const Offset(.08, -.07), width: .22, height: .26),
        Paint()..color = near(cap),
      )
      ..restore()
      ..drawLine(
        const Offset(-.118, .008),
        const Offset(.112, -.022),
        stroke(Color.lerp(near(cap), const Color(0xFFFFFFFF), .30)!, .042),
      )
      ..drawCircle(const Offset(-.045, -.155), .038, Paint()..color = near(cap))
      ..restore();
  }

  static Color _under(Color c, double warmth) => Color.from(
    alpha: 1,
    red: clamp01(c.r * lerp(_moon.$1, _flame.$1, warmth)),
    green: clamp01(c.g * lerp(_moon.$2, _flame.$2, warmth)),
    blue: clamp01(c.b * lerp(_moon.$3, _flame.$3, warmth)),
  );
}
