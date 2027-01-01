import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../scenery/noise.dart' show clamp01, lerp, smoothstep;
import 'milestone.dart';

/// The app's mark: a milestone whose painted cap ends in a ridge, so the stone
/// is also a window on to a snow peak under a yellow sky, with a path to it.
///
/// Animate [t] from 0 to 1 and it paints itself: the sky runs down the stone,
/// the peak is left standing, then the path is walked from the foot to the top.
class TrailMark extends StatelessWidget {
  const TrailMark({
    this.height = 96,
    this.t = 1,
    this.sky = capYellow,
    this.trail = StonePaint.ink,
    super.key,
  });

  final double height;
  final double t;
  final Color sky;
  final Color trail;

  /// The yellow of a national highway milestone.
  static const capYellow = Color(0xFFFFB81C);

  /// Width over height.
  static const aspect = 74 / 100;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Trekperience',
    image: true,
    child: CustomPaint(
      size: Size(height * aspect, height),
      painter: TrailMarkPainter(t: t, sky: sky, trail: trail),
    ),
  );
}

/// Draws the mark to fill its canvas. Public so the icon generator can use it.
class TrailMarkPainter extends CustomPainter {
  const TrailMarkPainter({
    this.t = 1,
    this.sky = TrailMark.capYellow,
    this.trail = StonePaint.ink,
    this.snow = StonePaint.white,
  });

  final double t;
  final Color sky;
  final Color trail;
  final Color snow;

  /// The geometry lives in a 74 x 100 box.
  static const box = Size(74, 100);

  static Path stone() => Path()
    ..moveTo(0, 37)
    ..arcToPoint(const Offset(74, 37), radius: const Radius.circular(37))
    ..lineTo(74, 94)
    ..quadraticBezierTo(74, 100, 68, 100)
    ..lineTo(6, 100)
    ..quadraticBezierTo(0, 100, 0, 94)
    ..close();

  /// The snow, from the ridge down. One main summit and a shoulder.
  static Path snows() => Path()
    ..moveTo(0, 72)
    ..lineTo(12, 60)
    ..lineTo(17, 62.5)
    ..lineTo(36, 31)
    ..lineTo(47, 49)
    ..lineTo(51, 46)
    ..lineTo(74, 72)
    ..lineTo(74, 100)
    ..lineTo(0, 100)
    ..close();

  /// The middle of the path and its half-width at [u], 0 at the foot and 1 at
  /// the summit.
  static (Offset, double) trailAt(double u) {
    final y = lerp(100, 42, u);
    final swing = math.sin(u * math.pi * 2.05 + .35) * lerp(15, 1.5, math.pow(u, .8).toDouble());
    final x = lerp(33, 36.4, u) + swing;
    return (Offset(x, y), lerp(7.2, .7, math.pow(u, .62).toDouble()));
  }

  static Path walked(double to) {
    const steps = 48;
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final u = i / steps * to;
      final (at, half) = trailAt(u);
      left.add(at.translate(-half, 0));
      right.add(at.translate(half, 0));
    }
    return Path()..addPolygon([...left, ...right.reversed], true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / box.width, size.height / box.height)
      ..clipPath(stone());
    canvas.drawRect(Offset.zero & box, Paint()..color = snow);

    // Paint runs down the stone and stops at the ridge.
    final painted = smoothstep(0, .55, t) * 80;
    if (painted > 0) {
      final sky = Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(0, 0, box.width, painted)),
        snows(),
      );
      canvas.drawPath(sky, Paint()..color = this.sky);
    }
    final gone = clamp01((t - .45) / .55);
    if (gone > 0) canvas.drawPath(walked(gone), Paint()..color = trail);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TrailMarkPainter old) =>
      old.t != t || old.sky != sky || old.trail != trail || old.snow != snow;
}
