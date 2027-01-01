import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/theme/space.dart';
import '../../core/ui/milestone.dart';

/// A milestone that changes its colour one brush stroke at a time.
///
/// The cap starts in the colour of who you are and every finished step lays one
/// stroke of who you will be across it. A new stroke is painted in front of
/// you, brush and all.
class PaintedStone extends StatefulWidget {
  const PaintedStone({
    required this.strokes,
    required this.of,
    required this.from,
    required this.to,
    this.width = 148,
    this.child,
    super.key,
  });

  /// Which strokes are there, counted from the top.
  final Set<int> strokes;

  /// How many make a whole cap.
  final int of;
  final Color from;
  final Color to;
  final double width;

  /// Sits on the white face.
  final Widget? child;

  /// How long one stroke takes.
  static const stroke = Duration(milliseconds: 1350);

  @override
  State<PaintedStone> createState() => _PaintedStoneState();
}

class _PaintedStoneState extends State<PaintedStone> with SingleTickerProviderStateMixin {
  late final _brush = AnimationController(vsync: this, duration: PaintedStone.stroke, value: 1);

  /// The strokes the brush is laying now.
  Set<int> _wet = const {};

  @override
  void didUpdateWidget(PaintedStone old) {
    super.didUpdateWidget(old);
    final fresh = widget.strokes.difference(old.strokes);
    if (fresh.isEmpty) return;
    _wet = fresh;
    Motion.reduced(context) ? _brush.value = 1 : _brush.forward(from: 0);
  }

  @override
  void dispose() {
    _brush.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      foregroundPainter: _StrokePainter(
        brush: _brush,
        dry: widget.strokes.difference(_wet),
        wet: _wet.intersection(widget.strokes),
        of: widget.of,
        color: widget.to,
      ),
      child: RoadStone(
        cap: widget.from,
        width: widget.width,
        seed: 5,
        capShare: _StrokePainter.capShare,
        child: widget.child,
      ),
    ),
  );
}

class _StrokePainter extends CustomPainter {
  _StrokePainter({
    required this.brush,
    required this.dry,
    required this.wet,
    required this.of,
    required this.color,
  }) : super(repaint: brush);

  final Animation<double> brush;
  final Set<int> dry;
  final Set<int> wet;
  final int of;
  final Color color;

  static const capShare = .46;

  /// The bristles of the brush, each of which leaves its own line.
  static const _bristles = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = w * 1.3;
    final band = h * capShare / of;
    canvas
      ..save()
      ..clipPath(StoneBorder(foot: w * .05).getOuterPath(Rect.fromLTWH(0, 0, w, h)));
    for (final i in dry) {
      _lay(canvas, i, band, w, 1);
    }
    final t = brush.value;
    final reach = Curves.easeInOut.transform(clamp01((t - .18) / .66));
    for (final i in wet) {
      if (reach > 0) _lay(canvas, i, band, w, reach);
    }
    canvas.restore();
    if (t <= 0 || t >= 1) return;
    for (final i in wet) {
      _tool(canvas, i, band, w, t, reach);
    }
  }

  /// Where the tip of the brush is, in widths of the stone. Strokes take turns
  /// in coming from the left and from the right.
  static double _tip(int stroke, double reach) =>
      stroke.isEven ? lerp(-.10, 1.12, reach) : lerp(1.10, -.12, reach);

  void _lay(Canvas canvas, int stroke, double band, double w, double reach) {
    final r = math.Random(stroke * 7 + 3);
    final from = stroke.isEven ? -.14 * w : 1.14 * w;
    final tip = _tip(stroke, reach) * w;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final thick = (band + 3) / _bristles;
    for (var k = 0; k < _bristles; k++) {
      final y = stroke * band + (k + .5) * thick - 1.5;
      // The outer bristles drag behind, so the end of a stroke is ragged.
      final drag = (r.nextDouble() * .07 + .05 * (k / (_bristles - 1) * 2 - 1).abs()) * w;
      final end = stroke.isEven ? tip - drag : tip + drag;
      if (stroke.isEven ? end <= from : end >= from) continue;
      final shade = (r.nextDouble() - .5) * .10;
      line
        ..strokeWidth = thick + 1.4
        ..color = Color.lerp(color, shade > 0 ? Colors.white : Colors.black, shade.abs())!;
      // A hand is not a ruler: the whole stroke sways a little.
      final sway = Path()..moveTo(from, y);
      for (var i = 1; i <= 12; i++) {
        final x = lerp(from, end, i / 12);
        sway.lineTo(x, y + math.sin(x / w * 7 + stroke * 2) * band * .05);
      }
      canvas.drawPath(sway, line);
    }
  }

  /// The brush itself: it comes in, pulls the stroke and lifts off.
  void _tool(Canvas canvas, int stroke, double band, double w, double t, double reach) {
    final side = stroke.isEven ? 1.0 : -1.0;
    final come = smoothstep(0, .2, t), go = smoothstep(.84, 1, t);
    final there = come * (1 - go);
    final away = (1 - come) + go;
    final tip = Offset(
      _tip(stroke, reach) * w + side * (1 - come) * -w * .22 + side * go * w * .10,
      (stroke + .5) * band - away * w * .28,
    );
    canvas
      ..save()
      ..translate(tip.dx, tip.dy)
      // The handle leans towards where the stroke is going.
      ..rotate(side * lerp(.92, 1.12, reach));
    final wide = band * .92, tall = w * .15;
    Paint paint(Color c) => Paint()..color = c.withValues(alpha: there);
    canvas
      ..drawPath(
        Path()
          ..moveTo(-wide * .42, 0)
          ..quadraticBezierTo(0, wide * .16, wide * .42, 0)
          ..lineTo(wide * .5, -tall)
          ..lineTo(-wide * .5, -tall)
          ..close(),
        paint(color),
      )
      ..drawRect(Rect.fromLTWH(-wide * .5, -tall * 1.62, wide, tall * .66), paint(_ferrule))
      ..drawRect(Rect.fromLTWH(-wide * .5, -tall * 1.36, wide, 1.2), paint(_ferruleDark))
      ..drawPath(
        Path()
          ..moveTo(-wide * .5, -tall * 1.6)
          ..cubicTo(-wide * .5, -tall * 2.3, -wide * .17, -tall * 2.3, -wide * .17, -tall * 3)
          ..lineTo(-wide * .13, -tall * 4.1)
          ..arcToPoint(Offset(wide * .13, -tall * 4.1), radius: Radius.circular(wide * .13))
          ..lineTo(wide * .17, -tall * 3)
          ..cubicTo(wide * .17, -tall * 2.3, wide * .5, -tall * 2.3, wide * .5, -tall * 1.6)
          ..close(),
        paint(_handle),
      )
      ..restore();
  }

  static const _ferrule = Color(0xFFAEB9C0);
  static const _ferruleDark = Color(0xFF7C8991);
  static const _handle = Color(0xFFB5542F);

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.color != color ||
      old.of != of ||
      old.dry.length != dry.length ||
      old.wet.length != wet.length ||
      !old.dry.containsAll(dry);
}
