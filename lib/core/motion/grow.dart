import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Makes room for its child at its own pace when that changes size.
///
/// With reduced motion the new size is simply there. An [AnimatedSize] that
/// takes no time cannot do that: it finishes while it is being laid out, which
/// Flutter does not allow.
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
