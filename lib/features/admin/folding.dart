import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';

/// Folds a sheet of paper in half, lower edge up, and puts it away. What is
/// below moves up as it goes.
class Folding extends StatelessWidget {
  const Folding({required this.t, required this.child, super.key});

  /// 0 flat, 1 gone.
  final Animation<double> t;
  final Widget child;

  static const _fold = Interval(0, .58, curve: Motion.cross);
  static const _away = Interval(.58, 1, curve: Motion.descend);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: t,
    child: child,
    builder: (context, page) {
      if (t.value == 0) return page!;
      final fold = _fold.transform(t.value), away = _away.transform(t.value);
      final turned = fold > .5;
      return Align(
        alignment: Alignment.topCenter,
        heightFactor: lerp(1, .5, fold) * (1 - away),
        child: Opacity(
          opacity: 1 - away,
          child: Transform.scale(
            scale: 1 - .24 * away,
            alignment: const Alignment(.8, -1),
            child: Stack(
              children: [
                ClipRect(clipper: const _Half(top: true), child: page),
                Positioned.fill(
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, .0011)
                      ..rotateX(math.pi * fold),
                    child: ClipRect(
                      clipper: const _Half(top: false),
                      child: turned ? const _Back() : page,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// The blank side of the sheet, in the shade of its own fold.
class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(c.surface, c.night ? Colors.black : c.inkFaint, .16),
        borderRadius: Corners.cardAll,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _Half extends CustomClipper<Rect> {
  const _Half({required this.top});

  final bool top;

  @override
  Rect getClip(Size size) => top
      ? Rect.fromLTWH(0, 0, size.width, size.height / 2)
      : Rect.fromLTWH(0, size.height / 2, size.width, size.height / 2);

  @override
  bool shouldReclip(_Half old) => old.top != top;
}
