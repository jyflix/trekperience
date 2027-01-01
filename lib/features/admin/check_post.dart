import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/ui/controls.dart';

/// A stretch of the road that runs down the controls, with the check post on
/// it: a forest barrier that is up or down across the road, or a mast on which
/// the drill flag is hoisted.
///
/// Takes the height of [child], which stands beside the road. Stretches put
/// under one another join up.
class CheckPost extends StatefulWidget {
  const CheckPost({
    required this.usual,
    required this.child,
    this.mast = false,
    this.first = false,
    this.last = false,
    super.key,
  });

  /// Barrier up, or no flag on the mast.
  final bool usual;
  final bool mast;

  /// The road comes out of nothing above the first post and ends after the
  /// last.
  final bool first;
  final bool last;
  final Widget child;

  /// How much room the road takes, with the gap to the words.
  static const double width = 92;

  @override
  State<CheckPost> createState() => _CheckPostState();
}

class _CheckPostState extends State<CheckPost> with TickerProviderStateMixin {
  /// 0 as usual, 1 closed. Goes a little past both, since a barrier bounces.
  late final _closed = AnimationController.unbounded(vsync: this, value: widget.usual ? 0 : 1);
  late final _wind = AnimationController(vsync: this, duration: const Duration(seconds: 2));

  static final _heavy = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 780),
    bounce: .42,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _blow();
  }

  @override
  void didUpdateWidget(CheckPost old) {
    super.didUpdateWidget(old);
    _blow();
    if (old.usual == widget.usual) return;
    final to = widget.usual ? 0.0 : 1.0;
    if (Motion.reduced(context)) {
      _closed.value = to;
    } else {
      _closed.animateWith(SpringSimulation(_heavy, _closed.value, to, 0));
    }
  }

  /// Only a flag that is up needs wind.
  void _blow() {
    if (widget.mast && !widget.usual && !Motion.reduced(context)) {
      if (!_wind.isAnimating) _wind.repeat();
    } else {
      _wind.stop();
    }
  }

  @override
  void dispose() {
    _closed.dispose();
    _wind.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PostPainter(
      closed: _closed,
      wind: _wind,
      mast: widget.mast,
      first: widget.first,
      last: widget.last,
      palette: context.palette,
    ),
    child: Padding(
      padding: const EdgeInsets.only(left: CheckPost.width),
      child: widget.child,
    ),
  );
}

class _PostPainter extends CustomPainter {
  _PostPainter({
    required this.closed,
    required this.wind,
    required this.mast,
    required this.first,
    required this.last,
    required this.palette,
  }) : super(repaint: Listenable.merge([closed, wind]));

  final Animation<double> closed;
  final Animation<double> wind;
  final bool mast;
  final bool first;
  final bool last;
  final Palette palette;

  static const _left = 14.0, _right = 62.0, _red = Color(0xFFC8102E);
  static const _white = Color(0xFFFBFAF5);

  @override
  void paint(Canvas canvas, Size size) {
    _road(canvas, size);
    mast ? _mast(canvas) : _barrier(canvas);
  }

  void _road(Canvas canvas, Size size) {
    final road = Rect.fromLTRB(_left, first ? 6 : 0, _right, size.height);
    final shape = RRect.fromRectAndCorners(
      road,
      topLeft: Radius.circular(first ? 24 : 0),
      topRight: Radius.circular(first ? 24 : 0),
      bottomLeft: Radius.circular(last ? 24 : 0),
      bottomRight: Radius.circular(last ? 24 : 0),
    );
    canvas.drawRRect(shape, Paint()..color = palette.sunken);
    final dash = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = palette.inkFaint.withValues(alpha: .5);
    for (var y = road.top + 16; y < size.height - 14; y += 26) {
      canvas.drawLine(Offset(road.center.dx, y), Offset(road.center.dx, y + 12), dash);
    }
  }

  void _lamp(Canvas canvas, Offset at, double shut) {
    final colour = Color.lerp(palette.good, palette.danger, clamp01(shut))!;
    canvas
      ..drawCircle(at, 6.5, Paint()..color = colour.withValues(alpha: .22))
      ..drawCircle(at, 3.6, Paint()..color = colour);
  }

  void _post(Canvas canvas, double x, double top, double foot) {
    canvas
      ..drawOval(
        Rect.fromCenter(center: Offset(x, foot), width: 20, height: 6),
        Paint()..color = palette.ink.withValues(alpha: palette.night ? .3 : .14),
      )
      ..drawRRect(
        RRect.fromLTRBR(x - 4, top, x + 4, foot, const Radius.circular(2.5)),
        Paint()..color = palette.night ? const Color(0xFF8FA0AA) : const Color(0xFF50606B),
      );
  }

  void _barrier(Canvas canvas) {
    const foot = 74.0, pivot = Offset(8, 46);
    final shut = closed.value;
    _post(canvas, pivot.dx, 36, foot);

    // The fork the bar comes down into.
    canvas.drawLine(
      const Offset(70, foot),
      const Offset(70, 50),
      Paint()
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = palette.night ? const Color(0xFF8FA0AA) : const Color(0xFF50606B),
    );

    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      // The fork stops it at level, so it can only bounce upwards.
      ..rotate(-lerp(1.28, 0, shut > 1 ? 2 - shut : shut));
    const bar = Rect.fromLTRB(-9, -3.6, 64, 3.6);
    final shape = RRect.fromRectAndRadius(bar, const Radius.circular(3.6));
    canvas
      ..drawRRect(shape, Paint()..color = _white)
      ..save()
      ..clipRRect(shape);
    for (var x = 2.0; x < bar.right; x += 17) {
      canvas.drawPath(
        Path()
          ..moveTo(x + 2, bar.top)
          ..lineTo(x + 10, bar.top)
          ..lineTo(x + 7, bar.bottom)
          ..lineTo(x - 1, bar.bottom)
          ..close(),
        Paint()..color = _red,
      );
    }
    canvas
      ..restore()
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = const Color(0x5514202A),
      )
      // The stone that balances it.
      ..drawRRect(
        RRect.fromLTRBR(-14, -6.5, -5, 7.5, const Radius.circular(3)),
        Paint()..color = const Color(0xFF7D8B93),
      )
      ..restore();
    _lamp(canvas, Offset(pivot.dx, 62), shut);
  }

  void _mast(Canvas canvas) {
    const x = 70.0, foot = 84.0, top = 8.0;
    final up = clamp01(closed.value);
    _post(canvas, x, 60, foot);
    canvas.drawLine(
      const Offset(x, foot - 6),
      const Offset(x, top),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = palette.night ? const Color(0xFF8FA0AA) : const Color(0xFF50606B),
    );
    canvas.drawCircle(const Offset(x, top - 1), 3, Paint()..color = palette.sun);
    if (up == 0) return;

    // Hoisted from the foot of the mast, opening as it goes.
    final y = lerp(56, top + 3, up), out = 46 * (.3 + .7 * up);
    final gust = wind.value * 2 * math.pi;
    Offset edge(double u, double down) => Offset(
      x - 2 - out * u,
      y + down * lerp(1, .86, u) + 3.2 * u * math.sin(gust + u * 4.2) + 2 * u,
    );
    final cloth = Path()..moveTo(edge(0, 0).dx, edge(0, 0).dy);
    for (var i = 1; i <= 12; i++) {
      final p = edge(i / 12, 0);
      cloth.lineTo(p.dx, p.dy);
    }
    for (var i = 12; i >= 0; i--) {
      final p = edge(i / 12, 27);
      cloth.lineTo(p.dx, p.dy);
    }
    cloth.close();
    final (_, blue) = Tone.info.of(palette);
    canvas
      ..drawPath(cloth, Paint()..color = blue)
      ..drawCircle(
        edge(.5, 13.5),
        6.5 * up,
        Paint()..color = palette.night ? palette.ground : _white,
      );
  }

  @override
  bool shouldRepaint(_PostPainter old) =>
      old.palette != palette || old.mast != mast || old.first != first || old.last != last;
}
