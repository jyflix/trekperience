import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// A short code, one digit to a stone. The stones shake their heads at a wrong
/// code and are painted yellow, one after another, by the right one.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes({required this.code, required this.onRight, this.focusNode, super.key});

  final String code;
  final FocusNode? focusNode;

  /// Runs once the last stone is painted.
  final VoidCallback onRight;

  @override
  State<CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<CodeBoxes> with TickerProviderStateMixin {
  final _typed = TextEditingController();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 440));
  late final _paint = AnimationController(vsync: this, duration: const Duration(milliseconds: 820));
  bool _wrong = false;
  bool _right = false;

  @override
  void dispose() {
    _typed.dispose();
    _shake.dispose();
    _paint.dispose();
    super.dispose();
  }

  void _changed(String text) {
    setState(() => _wrong = _wrong && text.isEmpty);
    if (text.length == widget.code.length) text == widget.code ? _accept() : _refuse();
  }

  Future<void> _accept() async {
    setState(() => _right = true);
    Haptics.land();
    if (Motion.reduced(context)) {
      _paint.value = 1;
    } else {
      await _paint.forward().orCancel.catchError((_) {});
      if (!mounted) return;
    }
    widget.onRight();
  }

  Future<void> _refuse() async {
    final wrong = _typed.text;
    setState(() => _wrong = true);
    Haptics.strike();
    if (!Motion.reduced(context)) {
      await _shake.forward(from: 0).orCancel.catchError((_) {});
      if (!mounted) return;
    }
    // Somebody quick has begun to put it right already.
    if (_typed.text == wrong) setState(_typed.clear);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            ExcludeSemantics(
              child: AnimatedBuilder(
                animation: Listenable.merge([_shake, _paint]),
                builder: (_, _) => Transform.translate(
                  offset: Offset(math.sin(_shake.value * math.pi * 6) * 11 * (1 - _shake.value), 0),
                  child: Row(
                    children: [
                      for (var i = 0; i < widget.code.length; i++) ...[
                        if (i > 0) const SizedBox(width: 11),
                        Flexible(
                          child: _Box(
                            digit: i < _typed.text.length ? _typed.text[i] : '',
                            next: !_right && i == _typed.text.length,
                            wrong: _wrong,
                            painted: Motion.cross.transform(clamp01(_paint.value * 2.2 - i * .4)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            // The field itself lies over the stones, unseen, so that paste,
            // one-time codes and screen readers work as they do anywhere.
            Positioned.fill(
              child: Semantics(
                label: 'Code, ${widget.code.length} digits',
                child: TextField(
                  controller: _typed,
                  readOnly: _right,
                  focusNode: widget.focusNode,
                  expands: true,
                  maxLines: null,
                  showCursor: false,
                  onChanged: _changed,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.code.length),
                  ],
                  style: Type.body.copyWith(color: Colors.transparent),
                  decoration: const InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AnimatedOpacity(
          duration: Motion.base,
          opacity: _wrong ? 1 : 0,
          child: Semantics(
            liveRegion: _wrong,
            child: Text(
              _wrong ? 'That is not the code. In this demo it is ${widget.code}.' : '',
              style: Type.small.copyWith(color: c.danger),
            ),
          ),
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.digit, required this.next, required this.wrong, required this.painted});

  final String digit;
  final bool next;
  final bool wrong;
  final double painted;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final edge = wrong ? c.danger : (next ? c.ink : c.line);
    return Container(
      constraints: const BoxConstraints(maxWidth: 62),
      height: 74,
      decoration: ShapeDecoration(
        color: Color.lerp(c.surface, c.sun, painted),
        shape: StoneBorder(
          foot: 9,
          side: BorderSide(
            color: Color.lerp(edge, c.sun, painted)!,
            width: next || wrong ? 1.8 : 1.2,
          ),
        ),
      ),
      alignment: const Alignment(0, .24),
      child: AnimatedSwitcher(
        duration: Motion.quick,
        transitionBuilder: (child, a) => ScaleTransition(
          scale: a,
          child: FadeTransition(opacity: a, child: child),
        ),
        child: Text(
          digit,
          key: ValueKey(digit),
          textScaler: TextScaler.noScaling,
          style: Type.figure(36).copyWith(color: Color.lerp(c.ink, c.onSun, painted)),
        ),
      ),
    );
  }
}
