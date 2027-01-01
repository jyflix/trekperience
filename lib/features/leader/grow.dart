import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';

/// Moves to the size of its child when that changes. Without motion the child
/// simply has its size: an [AnimatedSize] that takes no time changes itself
/// while it is being laid out, which Flutter does not allow.
class Grow extends StatelessWidget {
  const Grow({
    required this.child,
    this.duration = Motion.base,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget child;
  final Duration duration;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? Align(alignment: alignment, heightFactor: 1, child: child)
      : AnimatedSize(duration: duration, curve: Motion.ascend, alignment: alignment, child: child);
}
