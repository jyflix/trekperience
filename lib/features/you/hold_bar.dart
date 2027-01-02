import 'package:flutter/gestures.dart' show kPanSlop;
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/second_tap.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// A wide button for something that cannot be taken back. It has to be held
/// until it has filled up; letting go or sliding away empties it again.
class HoldBar extends StatefulWidget {
  const HoldBar({required this.label, required this.onConfirmed, super.key});

  final String label;
  final VoidCallback onConfirmed;

  static const hold = Duration(milliseconds: 1600);

  @override
  State<HoldBar> createState() => _HoldBarState();
}

class _HoldBarState extends State<HoldBar> with SingleTickerProviderStateMixin {
  late final _fill = AnimationController(
    vsync: this,
    duration: HoldBar.hold,
    reverseDuration: Motion.base,
    // The wait is a lock, not a movement, so it keeps its length on a phone
    // that plays no animations.
    animationBehavior: AnimationBehavior.preserve,
  );
  Offset _down = Offset.zero;
  int _beat = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _fill
      ..addListener(() {
        final beat = (_fill.value * 6).floor();
        if (beat > _beat) Haptics.tap();
        _beat = beat;
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _confirm();
      });
  }

  void _confirm() {
    if (_done) return;
    _done = true;
    Haptics.strike();
    widget.onConfirmed();
  }

  void _letGo() {
    if (!_done) _fill.reverse();
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  Widget _plate(Color ground, Color ink) => Container(
    color: ground,
    alignment: Alignment.center,
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    child: Text(
      widget.label,
      textAlign: TextAlign.center,
      style: Type.label.copyWith(fontSize: 16, color: ink),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      button: true,
      label: widget.label,
      // A screen reader has its own way of confirming.
      onTap: _confirm,
      excludeSemantics: true,
      child: SecondTap.held(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            _down = event.position;
            if (!_done) _fill.forward();
          },
          onPointerMove: (event) {
            if ((event.position - _down).distance > kPanSlop) _letGo();
          },
          onPointerUp: (_) => _letGo(),
          onPointerCancel: (_) => _letGo(),
          child: ClipRRect(
            borderRadius: Corners.controlAll,
            child: Stack(
              children: [
                _plate(c.dangerWash, c.danger),
                Positioned.fill(
                  child: ClipRect(
                    clipper: _Filled(_fill),
                    child: _plate(c.danger, c.night ? c.ground : Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Filled extends CustomClipper<Rect> {
  _Filled(this.fill) : super(reclip: fill);

  final Animation<double> fill;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fill.value, size.height);

  @override
  bool shouldReclip(_Filled old) => old.fill != fill;
}
