import 'package:flutter/widgets.dart';

import '../../core/motion/motion.dart';

/// Makes room for its child at its own pace when that changes size. With
/// reduced motion the new size is simply there.
class Grow extends StatelessWidget {
  const Grow({
    required this.child,
    this.duration = Motion.base,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? child
      : AnimatedSize(duration: duration, curve: Motion.ascend, alignment: alignment, child: child);
}
