import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';

/// Ruled lines to write on, straight on the page. What is written is kept as it
/// is typed: a phone that dies on the bus home takes nothing with it.
class RuledNotes extends StatefulWidget {
  const RuledNotes({required this.text, required this.onChanged, super.key});

  final String text;

  /// Null for someone who may only read.
  final ValueChanged<String>? onChanged;

  @override
  State<RuledNotes> createState() => _RuledNotesState();
}

class _RuledNotesState extends State<RuledNotes> {
  late final _text = TextEditingController(text: widget.text);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(RuledNotes old) {
    super.didUpdateWidget(old);
    // Undo and a reset change the text from outside.
    if (widget.text != _text.text && !_focus.hasFocus) _text.text = widget.text;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final line = MediaQuery.textScalerOf(context).scale(Type.body.fontSize!) * 1.9;
    return ListenableBuilder(
      listenable: _focus,
      builder: (context, field) => TweenAnimationBuilder(
        tween: ColorTween(end: _focus.hasFocus ? c.inkFaint : c.line),
        duration: Motion.base,
        builder: (_, color, field) => CustomPaint(
          painter: _RulesPainter(color: color!, line: line),
          child: field,
        ),
        child: field,
      ),
      child: Semantics(
        label: 'Notes',
        child: TextField(
          controller: _text,
          focusNode: _focus,
          readOnly: widget.onChanged == null,
          onChanged: widget.onChanged,
          minLines: 4,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          scrollPadding: const EdgeInsets.all(70),
          style: Type.body.ink(context).copyWith(height: 1.9),
          strutStyle: StrutStyle(
            fontFamily: Type.body.fontFamily,
            fontSize: Type.body.fontSize,
            height: 1.9,
            forceStrutHeight: true,
          ),
          decoration: InputDecoration(
            isCollapsed: true,
            filled: false,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hintText: widget.onChanged == null ? null : 'Who came along, what the top was like',
            hintStyle: Type.body.faint(context).copyWith(height: 1.9),
          ),
        ),
      ),
    );
  }
}

class _RulesPainter extends CustomPainter {
  const _RulesPainter({required this.color, required this.line});

  final Color color;
  final double line;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var y = line; y <= size.height + 1; y += line) {
      canvas.drawLine(Offset(0, y - 2.5), Offset(size.width, y - 2.5), pen);
    }
  }

  @override
  bool shouldRepaint(_RulesPainter old) => old.color != color || old.line != line;
}
