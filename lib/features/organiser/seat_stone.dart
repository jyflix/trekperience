import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../domain/domain.dart';

/// A batch as a milestone being painted: one stroke of the brush for every
/// seat sold, from the foot up. A full batch is a finished stone.
///
/// The paler strokes are seats sold outside the app. When the number changes
/// the brush moves, so a new booking is something you can see arrive.
class SeatStone extends StatelessWidget {
  const SeatStone({
    required this.capacity,
    required this.sold,
    this.outside = 0,
    this.width = 64,
    this.t = 1,
    this.over = false,
    this.planted = true,
    this.seed = 3,
    super.key,
  });

  final int capacity;

  /// All seats sold, [outside] included.
  final int sold;
  final int outside;
  final double width;

  /// How far the first painting has got, for use inside a `Reveal`.
  final double t;

  /// The batch has come home or was called off: the paint has faded.
  final bool over;
  final bool planted;

  /// Gives each stone its own hand.
  final int seed;

  static double heightFor(double width) => width * 1.34;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: math.min(sold, capacity).toDouble()),
    duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
    curve: Motion.cross,
    builder: (context, painted, _) => CustomPaint(
      size: Size(width, heightFor(width) + (planted ? width * .1 : 0)),
      painter: _SeatStonePainter(
        capacity: math.max(1, capacity),
        painted: painted * clamp01(t),
        outside: outside,
        coat: over
            ? Color.lerp(Role.organiser.cap, context.palette.inkFaint, .72)!
            : Role.organiser.cap,
        night: context.palette.night,
        planted: planted,
        seed: seed,
      ),
    ),
  );
}

/// Plays from 0 to 1 once, as soon as it is there. For anything drawn inside a
/// sheet, where `Reveal` waits for a scroll that never comes.
class PaintIn extends StatelessWidget {
  const PaintIn({
    required this.builder,
    this.duration = const Duration(milliseconds: 1500),
    super.key,
  });

  final Widget Function(BuildContext context, double t) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: Motion.reduced(context) ? 1 : 0, end: 1),
    duration: duration,
    // The sheet is still rising for the first fifth.
    curve: const Interval(.18, 1, curve: Motion.cross),
    builder: (context, t, _) => builder(context, t),
  );
}

class _SeatStonePainter extends CustomPainter {
  _SeatStonePainter({
    required this.capacity,
    required this.painted,
    required this.outside,
    required this.coat,
    required this.night,
    required this.planted,
    required this.seed,
  });

  final int capacity, outside, seed;

  /// Seats painted so far; the fraction is the stroke under the brush.
  final double painted;
  final Color coat;
  final bool night, planted;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = planted ? size.height - w * .1 : size.height;
    final face = Rect.fromLTWH(0, 0, w, h);
    final shape = StoneBorder(foot: w * .07).getOuterPath(face);
    final rock = night ? const Color(0xFF31434F) : const Color(0xFFCBD4D7);

    if (planted) {
      canvas.drawOval(
        Rect.fromLTWH(-w * .1, h - w * .05, w * 1.24, w * .14),
        Paint()..color = const Color(0xFF071219).withValues(alpha: night ? .38 : .12),
      );
    }
    canvas
      ..drawPath(
        shape.shift(Offset(w * .045, -w * .008)),
        Paint()..color = Color.lerp(rock, const Color(0xFF1E2C36), .46)!,
      )
      ..save()
      ..clipPath(shape)
      ..drawRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-.9, -1),
            end: const Alignment(.8, 1),
            colors: [
              Color.lerp(rock, Colors.white, night ? .04 : .3)!,
              Color.lerp(rock, const Color(0xFF8A8F86), .2)!,
            ],
          ).createShader(face),
      );
    _strokes(canvas, rock, w, h);
    canvas.restore();
    if (planted) _grass(canvas, w, h);
  }

  /// Laid on by hand: no two strokes start or stop at quite the same place, so
  /// seats can be counted at the edges while the paint reads as one coat.
  void _strokes(Canvas canvas, Color rock, double w, double h) {
    final tall = h / capacity;
    final hand = math.Random(seed * 53 + 11);
    final coatOutside = Color.lerp(coat, rock, .5)!;
    final end = Radius.circular(math.min(tall * .5, w * .055));
    final wet = Paint();
    final seam = Paint()
      ..color = Colors.white.withValues(alpha: night ? .1 : .2)
      ..strokeWidth = math.min(1, tall * .14);
    for (var seat = 0; seat < capacity; seat++) {
      final from = hand.nextDouble() * w * .07, to = w - hand.nextDouble() * w * .07;
      final tone = hand.nextDouble() * .07;
      final own = clamp01(painted - seat);
      if (own <= 0) return;
      final reach = Curves.easeInOut.transform(own) * (to - from);
      final y = h - (seat + 1) * tall;
      final left = seat.isEven ? from : to - reach;
      if (reach < end.x * 2) return;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, y, reach, tall + .6), end),
        wet..color = Color.lerp(seat < outside ? coatOutside : coat, Colors.black, tone)!,
      );
      if (seat > 0) {
        canvas.drawLine(
          Offset(left + end.x, y + tall),
          Offset(left + reach - end.x, y + tall),
          seam,
        );
      }
    }
  }

  void _grass(Canvas canvas, double w, double h) {
    final r = math.Random(seed * 17 + 5);
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1, w * .018);
    for (var i = 0; i < 12; i++) {
      final side = i.isEven ? -1 : 1;
      final x = w * .5 + side * (w * .56 - r.nextDouble() * w * .22);
      final tall = w * (.06 + r.nextDouble() * .1);
      final lean = (r.nextDouble() - .5) * tall;
      canvas.drawPath(
        Path()
          ..moveTo(x, h + w * .04)
          ..quadraticBezierTo(x + lean * .2, h - tall * .4, x + lean, h + w * .04 - tall),
        blade
          ..color = Color.lerp(const Color(0xFF5E7F42), const Color(0xFFA9B45E), r.nextDouble())!,
      );
    }
  }

  @override
  bool shouldRepaint(_SeatStonePainter old) =>
      old.painted != painted ||
      old.capacity != capacity ||
      old.outside != outside ||
      old.coat != coat ||
      old.night != night;
}
