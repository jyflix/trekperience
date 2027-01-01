import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Anything that can be pressed. It sinks under the finger and springs back.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.depth = .035,
    this.label,
    this.selected,
    this.focusRadius = const BorderRadius.all(Radius.circular(18)),
    super.key,
  });

  final Widget child;

  /// Null disables the press and dims nothing; dim the child yourself.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// How far it sinks: .035 is 3.5% smaller.
  final double depth;

  /// Read out instead of the child's own text.
  final String? label;
  final bool? selected;
  final BorderRadius focusRadius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final _press = AnimationController.unbounded(vsync: this, value: 0);
  bool _focused = false;

  void _to(double target) {
    if (Motion.reduced(context)) {
      _press.value = 0;
      return;
    }
    _press.animateWith(SpringSimulation(Motion.give, _press.value, target, _press.velocity));
  }

  void _tap() {
    Haptics.tap();
    widget.onTap!();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      // Otherwise a button that stands alone among texts lends them its tap, and
      // a screen reader takes the whole paragraph for the button.
      container: true,
      button: true,
      enabled: on,
      selected: widget.selected,
      label: widget.label,
      onTap: on ? widget.onTap : null,
      excludeSemantics: widget.label != null,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (on) _tap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: on ? (_) => _to(1) : null,
          onTapUp: on ? (_) => _to(0) : null,
          onTapCancel: on ? () => _to(0) : null,
          onTap: on ? _tap : null,
          onLongPress: widget.onLongPress,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: widget.focusRadius,
              border: _focused
                  ? Border.all(color: Theme.of(context).colorScheme.secondary, width: 2.5)
                  : null,
            ),
            child: AnimatedBuilder(
              animation: _press,
              builder: (_, child) =>
                  Transform.scale(scale: 1 - widget.depth * _press.value, child: child),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
