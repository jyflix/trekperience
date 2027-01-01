import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/milestone.dart';

/// How far a lesson has got: someone on their way up a slope to its stone.
class SlopeStrip extends StatelessWidget {
  const SlopeStrip({required this.share, required this.label, super.key});

  /// 0 at the foot, 1 at the stone.
  final double share;

  /// What the picture says, in words.
  final String label;

  static const height = 62.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: share, end: share),
      duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 900),
      curve: Motion.cross,
      builder: (context, t, _) => CustomPaint(
        size: const Size(double.infinity, height),
        painter: _SlopePainter(t, context.palette),
      ),
    ),
  );
}

class _SlopePainter extends CustomPainter {
  const _SlopePainter(this.share, this.c);

  final double share;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, end = w - 15;
    Offset on(double u) {
      final x = lerp(12, end - 24, u);
      return Offset(x, _y(x, size));
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final here = on(clamp01(share));
    final done = Path()..moveTo(0, _y(0, size));
    for (var x = 4.0; x < here.dx; x += 4) {
      done.lineTo(x, _y(x, size));
    }
    done.lineTo(here.dx, here.dy);
    canvas.drawPath(done, pen..color = c.ink.withValues(alpha: .78));
    pen.color = Color.lerp(c.line, c.inkFaint, .35)!;
    for (var x = here.dx + 10; x < w; x += 11) {
      canvas.drawLine(Offset(x, _y(x, size)), Offset(x + 3.5, _y(x + 3.5, size)), pen);
    }

    final stone = Rect.fromLTWH(end - 12, _y(end, size) - 29, 23, 31);
    final shape = const StoneBorder(foot: 2).getOuterPath(stone);
    canvas
      ..drawPath(
        shape.shift(const Offset(1.4, 0)),
        Paint()..color = c.night ? const Color(0xFF1B2A35) : const Color(0xFF7F8F98),
      )
      ..drawPath(
        shape,
        Paint()
          ..color = share >= 1
              ? StonePaint.white
              : (c.night ? const Color(0xFF3B4E5B) : const Color(0xFFC9D2D5)),
      );
    if (share >= 1) {
      canvas
        ..save()
        ..clipPath(shape)
        ..drawRect(
          Rect.fromLTWH(stone.left, stone.top, stone.width, stone.height * .38),
          Paint()..color = c.sun,
        )
        ..restore();
    }
    Landmarks.trekker(canvas, Light.at(10), here.translate(0, 1), 36, share * 46);
  }

  static double _y(double x, Size size) =>
      lerp(size.height - 7, 33, Curves.easeInOut.transform(clamp01(x / size.width)));

  @override
  bool shouldRepaint(_SlopePainter old) => old.share != share || old.c != c;
}
