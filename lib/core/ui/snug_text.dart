import 'package:material_ui/material_ui.dart';

import '../theme/type.dart';

/// Text that narrows its letters before anything is cut off or broken. For
/// names that have to be recognised in a space of fixed width.
///
/// On one line the whole text is made to fit. With more [lines], its longest
/// word is, so that words wrap but never split.
class SnugText extends StatelessWidget {
  const SnugText(
    this.text, {
    required this.style,
    this.lines = 1,
    this.align = TextAlign.start,
    super.key,
  });

  final String text;
  final TextStyle style;
  final int lines;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Text(
      text,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: _fitted(box.maxWidth, Directionality.of(context), MediaQuery.textScalerOf(context)),
    ),
  );

  TextStyle _fitted(double room, TextDirection direction, TextScaler scaler) {
    final size = style.fontSize ?? 16;
    final mustFit = lines == 1 ? [text] : text.split(' ');
    final ways = [
      style,
      for (final width in const [92.0, 84.0, 76.0]) style.vary(width: width),
      style.vary(width: 75).copyWith(fontSize: size * .88),
    ];
    for (final way in ways) {
      final fits = mustFit.every((part) {
        final painter = TextPainter(
          text: TextSpan(text: part, style: way),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final ok = painter.width <= room;
        painter.dispose();
        return ok;
      });
      if (fits) return way;
    }
    return ways.last;
  }
}
