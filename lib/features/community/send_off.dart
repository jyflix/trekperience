import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import 'spark_flight.dart';

/// The card of a post that is on its way: it draws together into a point of
/// light.
class SendOffCard extends StatelessWidget {
  const SendOffCard({required this.progress, required this.child, super.key});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    child: child,
    builder: (context, child) {
      final t = clamp01(progress.value / SendOff.gathers);
      if (t == 0) return child!;
      return Opacity(
        opacity: 1 - smoothstep(.75, 1, t),
        child: Transform.scale(
          scale: lerp(1, .05, Motion.descend.transform(t)),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: const Color(0xFFFFC44D).withValues(alpha: smoothstep(.2, .9, t)),
              borderRadius: Corners.cardAll,
            ),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Turns the page into night while the spark climbs out of it.
class SendOff extends StatelessWidget {
  const SendOff({required this.progress, required this.card, required this.child, super.key});

  final Animation<double> progress;

  /// Where the spark starts.
  final GlobalKey card;
  final Widget child;

  /// When the card has become a spark.
  static const gathers = .5;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      AbsorbPointerWhile(progress, child: child),
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: progress,
            builder: (context, _) {
              final t = progress.value;
              if (t == 0) return const SizedBox.shrink();
              final size = MediaQuery.sizeOf(context);
              return ColoredBox(
                color: Color.lerp(
                  context.palette.ground,
                  Light.at(2.4).skyTop,
                  .9,
                )!.withValues(alpha: .96 * smoothstep(.25, .6, t)),
                child: t < gathers * .8
                    ? null
                    : CustomPaint(
                        painter: CometPainter(
                          (t - gathers * .8) / (1 - gathers * .8),
                          from: _center(size),
                          to: Offset(size.width * .5, -60),
                        ),
                      ),
              );
            },
          ),
        ),
      ),
    ],
  );

  /// The middle of the card, or of what can be seen of it.
  Offset _center(Size screen) {
    final box = card.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return screen.center(Offset.zero);
    final at = box.localToGlobal(box.size.center(Offset.zero));
    return Offset(at.dx, at.dy.clamp(screen.height * .2, screen.height * .8));
  }
}

/// No second thoughts once it is on its way.
class AbsorbPointerWhile extends StatelessWidget {
  const AbsorbPointerWhile(this.progress, {required this.child, super.key});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    child: child,
    builder: (_, child) => AbsorbPointer(absorbing: progress.value > 0, child: child),
  );
}
