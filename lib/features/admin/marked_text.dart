import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';

/// Where the words of [find] stand in [text], without overlaps.
List<TextRange> marksIn(String text, String find) {
  final page = text.toLowerCase();
  // "İ" and its like change length, and then no place would be right.
  if (page.length != text.length) return const [];
  final marks = <TextRange>[];
  for (final word in find.toLowerCase().split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    for (var at = page.indexOf(word); at >= 0; at = page.indexOf(word, at + word.length)) {
      marks.add(TextRange(start: at, end: at + word.length));
    }
  }
  marks.sort((a, b) => a.start.compareTo(b.start));
  final joined = <TextRange>[];
  for (final mark in marks) {
    if (joined.isNotEmpty && mark.start <= joined.last.end) {
      final last = joined.removeLast();
      joined.add(TextRange(start: last.start, end: math.max(last.end, mark.end)));
    } else {
      joined.add(mark);
    }
  }
  return joined;
}

/// Text in which the words somebody looks for are gone over with a yellow
/// marker, from left to right. Lines with a higher [order] get their turn
/// later.
class MarkedText extends StatelessWidget {
  const MarkedText(this.text, {required this.find, required this.style, this.order = 0, super.key});

  final String text;
  final String find;
  final TextStyle style;
  final int order;

  @override
  Widget build(BuildContext context) {
    final marks = marksIn(text, find);
    final words = Text(text, style: style);
    if (marks.isEmpty) return words;
    final int wait = 45 * math.min(order, 9), sweep = Motion.settle.inMilliseconds;
    return TweenAnimationBuilder(
      // A new word gets a new stroke.
      key: ValueKey(find.trim()),
      tween: Tween<double>(begin: Motion.reduced(context) ? 1 : 0, end: 1),
      duration: Duration(milliseconds: wait + sweep),
      builder: (context, t, child) => CustomPaint(
        painter: _Marker(
          text: text,
          marks: marks,
          t: Motion.cross.transform(clamp01((t * (wait + sweep) - wait) / sweep)),
          style: DefaultTextStyle.of(context).style.merge(style),
          scaler: MediaQuery.textScalerOf(context),
          direction: Directionality.of(context),
          color: context.palette.sun.withValues(alpha: context.palette.night ? .34 : .5),
        ),
        child: child,
      ),
      child: words,
    );
  }
}

class _Marker extends CustomPainter {
  const _Marker({
    required this.text,
    required this.marks,
    required this.t,
    required this.style,
    required this.scaler,
    required this.direction,
    required this.color,
  });

  final String text;
  final List<TextRange> marks;
  final double t;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    // Laid out like the words themselves, to learn where they stand.
    final page = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final ink = Paint()..color = color;
    for (final mark in marks) {
      final boxes = page.getBoxesForSelection(
        TextSelection(baseOffset: mark.start, extentOffset: mark.end),
      );
      for (final box in boxes) {
        final left = box.left - 2.5, width = box.right - box.left + 5;
        final tall = box.bottom - box.top;
        // A hand-drawn stroke is never quite level.
        canvas.drawPath(
          Path()
            ..moveTo(left, box.top + tall * .16)
            ..lineTo(left + width * t, box.top + tall * .1)
            ..lineTo(left + width * t + 1.5, box.bottom - tall * .1)
            ..lineTo(left + 1, box.bottom - tall * .04)
            ..close(),
          ink,
        );
      }
    }
    page.dispose();
  }

  @override
  bool shouldRepaint(_Marker old) =>
      old.t != t ||
      old.text != text ||
      old.style != style ||
      old.scaler != scaler ||
      old.color != color;
}
