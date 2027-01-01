import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import 'climb_world.dart';

/// The whole climb as an elevation line, in place of page dots: where you are,
/// how far is left, and how steep it gets. Tap a stop to go there.
class ClimbLine extends StatelessWidget {
  const ClimbLine({
    required this.climb,
    required this.onStop,
    required this.done,
    this.height = 50,
    super.key,
  });

  final ValueListenable<double> climb;
  final ValueChanged<int> onStop;

  /// The colour of the part already climbed.
  final Color done;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => onStop(
        ((d.localPosition.dx - _LinePainter.pad) /
                (box.maxWidth - _LinePainter.pad * 2) *
                ClimbWorld.last)
            .round()
            .clamp(0, ClimbWorld.last.toInt()),
      ),
      child: RepaintBoundary(
        child: CustomPaint(size: Size(box.maxWidth, height), painter: _LinePainter(climb, done)),
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.climb, this.done) : super(repaint: climb);

  final ValueListenable<double> climb;
  final Color done;

  static const pad = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    const low = ClimbWorld.village, high = ClimbWorld.summit;
    Offset spot(double u) => Offset(
      lerp(pad, size.width - pad, u / ClimbWorld.last),
      lerp(size.height - pad, pad, (ClimbWorld.metres(u) - low) / (high - low)),
    );
    Path line(double from, double to) {
      final steps = ((to - from) * 24).ceil().clamp(1, 200);
      final at = spot(from);
      final path = Path()..moveTo(at.dx, at.dy);
      for (var i = 1; i <= steps; i++) {
        final p = spot(lerp(from, to, i / steps));
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    final u = climb.value;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2;
    const ahead = Color(0x73FFFFFF);
    canvas
      ..drawPath(line(u, ClimbWorld.last), pen..color = ahead)
      ..drawPath(
        line(0, u),
        pen
          ..color = done
          ..strokeWidth = 3,
      );
    for (var stop = 0; stop <= ClimbWorld.last; stop++) {
      final reached = u >= stop - .02;
      canvas.drawCircle(
        spot(stop.toDouble()),
        reached ? 3.6 : 3,
        Paint()..color = reached ? done : const Color(0xFFB9C4D9),
      );
    }
    final here = spot(u);
    canvas
      ..drawCircle(here, 7.5, Paint()..color = done)
      ..drawCircle(here, 3, Paint()..color = const Color(0xFF1C1500));
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.climb != climb || old.done != done;
}
