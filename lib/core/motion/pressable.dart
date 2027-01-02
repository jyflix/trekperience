import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'second_tap.dart';

/// Anything that can be pressed. It sinks under the finger and springs back.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.depth = .035,
    this.label,
    this.selected,
    this.name,
    this.everyFinger = false,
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

  /// What it is, when quick taps are meant one by one although [label] changes
  /// with each of them: a counter says how far it has come. Otherwise another
  /// label or [selected] makes it another button. See [SecondTap].
  final String? name;

  /// Whether each finger taps for itself. Otherwise the first has to be lifted
  /// before the next one counts.
  final bool everyFinger;
  final BorderRadius focusRadius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final _press = AnimationController.unbounded(vsync: this, value: 0);
  bool _focused = false, _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = Motion.reduced(context);
  }

  void _to(double target) {
    // Kept from before: a button that goes away under a finger lets go of it
    // when there is nobody left to ask.
    if (_still) {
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
        child: _felt(
          SecondTap.named(
            (widget.name ?? widget.label, widget.selected),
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
      ),
    );
  }

  Widget _felt(Widget face) {
    final on = widget.onTap != null;
    if (!widget.everyFinger) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: on ? (_) => _to(1) : null,
        onTapUp: on ? (_) => _to(0) : null,
        onTapCancel: on ? () => _to(0) : null,
        onTap: on ? _tap : null,
        onLongPress: widget.onLongPress,
        child: face,
      );
    }
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        if (on)
          _EachFinger: GestureRecognizerFactoryWithHandlers<_EachFinger>(
            _EachFinger.new,
            (each) => each
              ..onDown = (() => _to(1))
              ..onLift = (() => _to(0))
              ..onTap = _tap,
          ),
      },
      child: face,
    );
  }
}

/// Hears every finger for itself. One alone may still begin to scroll the page.
/// Two at once are two thumbs in turn, and a page that scrolls may not have them:
/// it adds up how far both of them wander and takes that for a pull.
class _EachFinger extends OneSequenceGestureRecognizer {
  VoidCallback? onDown, onLift, onTap;

  /// Where each of them came down.
  final _from = <int, Offset>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _from[event.pointer] = event.position;
    onDown?.call();
    if (_from.length < 2) return;
    for (final finger in [..._from.keys]) {
      resolvePointer(finger, GestureDisposition.accepted);
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    final from = _from[event.pointer];
    if (from == null) return stopTrackingPointer(event.pointer);
    if (event is PointerCancelEvent || (event.position - from).distance > kTouchSlop) {
      resolvePointer(event.pointer, GestureDisposition.rejected);
      _drop(event.pointer);
    } else if (event is PointerUpEvent) {
      resolvePointer(event.pointer, GestureDisposition.accepted);
      _drop(event.pointer);
      onTap?.call();
    }
  }

  void _drop(int finger) {
    if (_from.remove(finger) == null) return;
    stopTrackingPointer(finger);
    if (_from.isEmpty) onLift?.call();
  }

  @override
  void rejectGesture(int pointer) => _drop(pointer);

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'each finger';
}
