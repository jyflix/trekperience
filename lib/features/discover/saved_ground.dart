import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// The place beside an odd stone: an outline, and a way to fill it.
class NextStone extends StatelessWidget {
  const NextStone({required this.faded, required this.onTap, super.key});

  final bool faded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return AnimatedOpacity(
      opacity: faded ? .3 : 1,
      duration: Motion.base,
      child: Pressable(
        onTap: faded ? null : onTap,
        label: 'Find another trek',
        child: CustomPaint(
          painter: _OutlinePainter(c.inkFaint),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: 28, color: c.inkSoft),
                const SizedBox(height: 6),
                Text(
                  'Find another',
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                  style: Type.smallStrong.soft(context),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = color;
    final stone = const StoneBorder(foot: 18).getOuterPath((Offset.zero & size).deflate(1));
    for (final metric in stone.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 10) {
        canvas.drawPath(metric.extractPath(at, math.min(at + 5, metric.length)), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.color != color;
}

/// The ground each row stands on.
class RowsPainter extends CustomPainter {
  const RowsPainter({required this.rows, required this.row, required this.foot, required this.c});

  final int rows;
  final double row, foot;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = c.inkFaint;
    for (var i = 0; i < rows; i++) {
      final y = i * row + foot + 2;
      final path = Path()..moveTo(-Space.gutter, y);
      for (var x = -Space.gutter; x < size.width + Space.gutter + 8; x += 8) {
        path.lineTo(x, y + math.sin(x * .021 + i * 1.9) * 1.5);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(RowsPainter old) =>
      old.rows != rows || old.row != row || old.foot != foot || old.c != c;
}
