import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';

/// A new post on its way: it comes up from below as a spark and drops into the
/// fire.
class SparkFlight extends StatelessWidget {
  const SparkFlight(this.progress, {required this.to, super.key});

  final Animation<double> progress;

  /// The heart of the fire.
  final Offset to;

  /// The moment it falls in, as a share of the whole.
  static const lands = .42;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    builder: (_, _) => progress.value >= lands
        ? const SizedBox.shrink()
        : CustomPaint(painter: CometPainter(progress.value / lands, to: to)),
  );
}

/// A glowing speck with a tail, somewhere on an arc that rises from the bottom
/// of the screen and bends over into [to].
class CometPainter extends CustomPainter {
  CometPainter(this.t, {required this.to, this.from});

  final double t;
  final Offset to;
  final Offset? from;

  Offset _at(double t, Size size) {
    final a = from ?? Offset(size.width * .74, size.height + 20);
    final over = from == null
        ? Offset(lerp(a.dx, to.dx, .35), to.dy - 130)
        // Nothing to bend over into when it is leaving the screen.
        : Offset(lerp(a.dx, to.dx, .5) + size.width * .22, lerp(a.dy, to.dy, .4));
    final u = clamp01(t);
    return a * ((1 - u) * (1 - u)) + over * (2 * u * (1 - u)) + to * (u * u);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Gathering speed on its way out, settling on its way in.
    final now = (from == null ? Motion.cross : Curves.easeInQuad).transform(clamp01(t));
    final head = _at(now, size);
    for (var i = 14; i > 0; i--) {
      final back = _at(now - i * .012, size);
      canvas.drawCircle(
        back,
        lerp(7, 1.5, i / 14),
        Paint()..color = const Color(0xFFFF8A2A).withValues(alpha: .3 * (1 - i / 15)),
      );
    }
    canvas
      ..drawCircle(
        head,
        26,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xA6FF9A33), Color(0x00FF7A1F)])
              .createShader(Rect.fromCircle(center: head, radius: 26)),
      )
      ..drawCircle(head, 6.5 + math.sin(t * 40) * .8, Paint()..color = const Color(0xFFFFC44D))
      ..drawCircle(head, 3.4, Paint()..color = const Color(0xFFFFF6DC));
  }

  @override
  bool shouldRepaint(CometPainter old) => old.t != t || old.to != to || old.from != from;
}

/// Opens a gap in the feed for a post that has just arrived and lets it glow
/// until it has cooled down.
class NewArrival extends StatelessWidget {
  const NewArrival(this.progress, {required this.child, super.key});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    builder: (context, child) {
      final t = clamp01((progress.value - SparkFlight.lands) / .22);
      final open = Motion.ascend.transform(t);
      final heat = clamp01((1 - progress.value) / .36) * open;
      return ClipRect(
        clipper: const _Sides(),
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: open,
          child: Opacity(
            opacity: clamp01(t * 1.6),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: Corners.cardAll,
                boxShadow: [
                  if (heat > 0)
                    BoxShadow(
                      color: context.palette.sun.withValues(alpha: .55 * heat),
                      blurRadius: 30,
                      spreadRadius: 2,
                    ),
                ],
              ),
              child: child,
            ),
          ),
        ),
      );
    },
    child: child,
  );
}

/// Cuts at the top and bottom only, so that the glow can spill over the sides.
class _Sides extends CustomClipper<Rect> {
  const _Sides();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-40, -30, size.width + 40, size.height);

  @override
  bool shouldReclip(_Sides old) => false;
}
