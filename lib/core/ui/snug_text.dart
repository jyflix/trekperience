import 'package:material_ui/material_ui.dart';

import '../theme/type.dart';

/// Text that narrows before it is cut off. The type family is variable, so a
/// long name such as "Kashmir Great Lakes" closes up a little instead of ending
/// in dots.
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

  /// How many lines it may take. Null for as many as it needs.
  final int? lines;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Text(
      text,
      maxLines: lines,
      overflow: lines == null ? null : TextOverflow.ellipsis,
      textAlign: align,
      style: _fitted(box.maxWidth, Directionality.of(context), MediaQuery.textScalerOf(context)),
    ),
  );

  TextStyle _fitted(double room, TextDirection direction, TextScaler scaler) {
    final size = style.fontSize ?? 16;
    final mustFit = lines == 1 ? [text] : text.split(RegExp(r'\s+'));
    double widest(TextStyle way) {
      var most = 0.0;
      for (final part in mustFit) {
        final painter = TextPainter(
          text: TextSpan(text: part, style: way),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (painter.width > most) most = painter.width;
        painter.dispose();
      }
      return most;
    }

    for (final way in [
      style,
      for (final width in const [92.0, 84.0, 76.0]) style.vary(width: width),
    ]) {
      if (widest(way) <= room) return way;
    }
    final smaller = style.vary(width: 75).copyWith(fontSize: size * .88);
    if (lines == 1) return smaller;
    // A word has nowhere to go but into the next line, in two halves. Rather
    // than that, it gets as small as it has to.
    final most = widest(smaller);
    return most <= room
        ? smaller
        : smaller.copyWith(fontSize: size * .88 * (room / most * .99).clamp(.5, 1));
  }
}
