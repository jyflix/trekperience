import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';

/// The round box people tick all through the weeks before a trek.
class TickMark extends StatelessWidget {
  const TickMark(this.on, {super.key});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return AnimatedContainer(
      duration: Motion.base,
      curve: Motion.ascend,
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? c.ink : c.surface,
        border: Border.all(color: on ? c.ink : c.inkFaint, width: 2),
      ),
      child: AnimatedScale(
        scale: on ? 1 : 0,
        duration: Motion.base,
        curve: Motion.ascend,
        child: Icon(Icons.check_rounded, size: 18, color: c.surface),
      ),
    );
  }
}

/// Folds its child away to nothing, and back.
class Fold extends StatelessWidget {
  const Fold({required this.open, required this.child, super.key});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) => Settling(
    alignment: Alignment.topCenter,
    child: open ? child : const SizedBox(width: double.infinity),
  );
}

/// Takes the size of its child gently, or at once for people who asked for
/// less movement.
class Settling extends StatelessWidget {
  const Settling({
    required this.child,
    this.alignment = Alignment.topCenter,
    this.duration = Motion.settle,
    super.key,
  });

  final Widget child;
  final Alignment alignment;
  final Duration duration;

  // An AnimatedSize that takes no time finishes during layout, which it may
  // not. So without motion there is none.
  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? child
      : AnimatedSize(duration: duration, curve: Motion.ascend, alignment: alignment, child: child);
}
