import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';

/// What the window shows over the camera for a moment after a pass.
typedef WindowPaint = ({Color color, Color ink, IconData? icon});

/// A window in the shape of a milestone, cut out of the dark. It stands on solid
/// ground, and what the pass says is written there, never over the picture.
///
/// After a pass it is brushed over from the foot up, holds for a breath and
/// clears again, so the next person in the queue can hold up theirs without
/// anybody touching the screen. A null icon draws a tick.
class StoneWindow extends StatefulWidget {
  const StoneWindow({required this.window, required this.paint, required this.turn, super.key});

  /// Where the hole is, in this widget's own space.
  final Rect window;
  final WindowPaint? paint;

  /// Counts the passes. A new number plays the paint again.
  final int turn;

  @override
  State<StoneWindow> createState() => _StoneWindowState();
}

class _StoneWindowState extends State<StoneWindow> with SingleTickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
    value: 1,
  );

  @override
  void didUpdateWidget(StoneWindow old) {
    super.didUpdateWidget(old);
    if (old.turn != widget.turn) _play.forward(from: 0);
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _WindowPainter(
              window: widget.window,
              paint_: widget.paint,
              play: _play,
              ground: context.palette.ground,
              still: Motion.reduced(context),
            ),
          ),
        ),
        if (widget.paint?.icon case final icon?)
          Positioned.fromRect(
            rect: widget.window,
            child: AnimatedBuilder(
              animation: _play,
              builder: (_, child) => Opacity(opacity: _shown(_play.value), child: child),
              child: Icon(icon, size: widget.window.width * .42, color: widget.paint!.ink),
            ),
          ),
      ],
    ),
  );

  static double _shown(double t) => t < .5 ? clamp01((t - .16) / .12) : clamp01((.84 - t) / .1);
}

class _WindowPainter extends CustomPainter {
  _WindowPainter({
    required this.window,
    required this.paint_,
    required this.play,
    required this.ground,
    required this.still,
  }) : super(repaint: play);

  final Rect window;
  final WindowPaint? paint_;
  final Animation<double> play;
  final Color ground;
  final bool still;

  static const _strokes = 8;

  /// Painted by here, held until there, clear at the end.
  static const _full = .3, _holds = .76;

  late final _stone = const StoneBorder(foot: 18).getOuterPath(window);

  @override
  void paint(Canvas canvas, Size size) {
    final t = play.value;
    final wet = paint_;
    canvas
      ..save()
      ..clipPath(
        Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), _stone),
      )
      ..drawRect(Offset.zero & size, Paint()..color = ground.withValues(alpha: .62))
      ..drawPath(_land(size), Paint()..color = ground)
      ..restore();
    if (wet != null && t < 1) {
      canvas
        ..save()
        ..clipPath(_stone);
      still ? _tint(canvas, wet.color, t) : _brush(canvas, wet.color, t);
      if (wet.icon == null) _tick(canvas, wet.ink, t);
      canvas.restore();
    }
    canvas.drawPath(
      _stone,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  /// The ground the stone is planted in, a little higher than its foot.
  Path _land(Size size) {
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 6; x += 6) {
      final u = x / size.width;
      path.lineTo(x, window.bottom - 13 - 7 * math.sin(u * 4.2 + .6) - 3 * math.sin(u * 13 + 2));
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  /// The strokes go on from the foot up, each from the other side, and come off
  /// the same way.
  void _brush(Canvas canvas, Color color, double t) {
    final on = clamp01(t / _full), off = clamp01((t - _holds) / (1 - _holds));
    final tall = window.height / _strokes + 8;
    final brush = Paint()..color = color;
    for (var i = 0; i < _strokes; i++) {
      double own(double t) => Curves.easeInOut.transform(clamp01(t * 1.6 - i / _strokes * .6));
      final reach = own(on) * window.width * 1.3, gone = own(off) * window.width * 1.3;
      if (reach <= gone) continue;
      final y = window.bottom - (i + 1) * window.height / _strokes - 4;
      final from = -window.width * .15;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          i.isEven
              ? Rect.fromLTRB(window.left + from + gone, y, window.left + from + reach, y + tall)
              : Rect.fromLTRB(window.right - from - reach, y, window.right - from - gone, y + tall),
          Radius.circular(tall / 2),
        ),
        brush,
      );
    }
  }

  void _tint(Canvas canvas, Color color, double t) {
    final there = t < _holds ? 1.0 : 1 - (t - _holds) / (1 - _holds);
    canvas.drawRect(window, Paint()..color = color.withValues(alpha: there));
  }

  void _tick(Canvas canvas, Color color, double t) {
    final drawn = still ? 1.0 : Motion.ascend.transform(clamp01((t - .16) / .2));
    final shown = clamp01((.86 - t) / .1);
    if (drawn <= 0 || shown <= 0) return;
    final w = window.width, h = window.height;
    final tick = Path()
      ..moveTo(window.left + w * .27, window.top + h * .53)
      ..lineTo(window.left + w * .44, window.top + h * .66)
      ..lineTo(window.left + w * .75, window.top + h * .36);
    final metric = tick.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * drawn),
      Paint()
        ..color = color.withValues(alpha: shown)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(8, w * .07)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_WindowPainter old) =>
      old.window != window || old.paint_ != paint_ || old.ground != ground || old.still != still;
}
