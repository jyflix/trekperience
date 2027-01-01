import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';

/// Shows the figure of eight that puts a compass right.
Future<void> showCalibration(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'Calibrate the compass',
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 190, child: _Eight()),
      const SizedBox(height: 18),
      Text(
        'Draw an eight in the air with the phone, a few times, and turn your wrist as you do.',
        style: Type.body.ink(context),
      ),
      const SizedBox(height: 10),
      Text(
        'Then step away from cars, steel and power banks, and take off a case with a magnet in it.',
        style: Type.body.soft(context),
      ),
      const SizedBox(height: 20),
      SunButton(label: 'Done', onPressed: () => Navigator.of(context).pop()),
    ],
  ),
);

class _Eight extends StatefulWidget {
  const _Eight();

  @override
  State<_Eight> createState() => _EightState();
}

class _EightState extends State<_Eight> with SingleTickerProviderStateMixin {
  late final _round = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _round
        ..stop()
        ..value = .08;
    } else if (!_round.isAnimating) {
      _round.repeat();
    }
  }

  @override
  void dispose() {
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'A phone drawing a figure of eight',
    child: RepaintBoundary(child: CustomPaint(painter: _EightPainter(_round, context.palette))),
  );
}

class _EightPainter extends CustomPainter {
  _EightPainter(this.round, this.c) : super(repaint: round);

  final Animation<double> round;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final a = math.min(size.width * .36, 140.0);
    final centre = size.center(Offset.zero);
    Offset at(double t) {
      final s = math.sin(t), k = math.cos(t);
      final d = 1 + s * s;
      return centre + Offset(a * k / d, a * 1.25 * s * k / d);
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = c.line;
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i <= 96; i++) {
      final point = at(i / 96 * 2 * math.pi);
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, pen);

    final now = round.value * 2 * math.pi;
    for (var i = 0; i < 26; i++) {
      canvas.drawLine(
        at(now - i * .035),
        at(now - (i + 1) * .035),
        pen..color = c.sun.withValues(alpha: 1 - i / 26),
      );
    }
    final here = at(now), next = at(now + .02);
    canvas
      ..save()
      ..translate(here.dx, here.dy)
      ..rotate((next - here).direction + math.pi / 2)
      // The turn of the wrist.
      ..scale(.62 + .38 * math.cos(now).abs(), 1)
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(-19, -36, 19, 36), const Radius.circular(8)),
        Paint()..color = c.ink,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-15.5, -32, 15.5, 32),
          const Radius.circular(5),
        ),
        Paint()..color = c.surface,
      )
      ..drawPath(
        Path()
          ..moveTo(0, -18)
          ..lineTo(7, 6)
          ..lineTo(0, 1)
          ..lineTo(-7, 6)
          ..close(),
        Paint()..color = c.danger,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_EightPainter old) => old.c != c;
}
