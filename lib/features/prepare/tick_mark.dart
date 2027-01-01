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
  Widget build(BuildContext context) => AnimatedSize(
    duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
    curve: Motion.ascend,
    alignment: Alignment.topCenter,
    child: open ? child : const SizedBox(width: double.infinity),
  );
}
