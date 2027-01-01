import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';

/// Makes room for its child at its own pace when that changes size. With
/// reduced motion the new size is simply there.
class Grow extends StatelessWidget {
  const Grow({required this.child, this.duration = Motion.settle, super.key});

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? child
      : AnimatedSize(
          duration: duration,
          curve: Motion.ascend,
          alignment: Alignment.topCenter,
          child: child,
        );
}
