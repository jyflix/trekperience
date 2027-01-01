import 'package:material_ui/material_ui.dart';

import '../theme/type.dart';

/// One line that narrows its letters before anything is cut off. For names
/// that have to be recognised in a space of fixed width.
class SnugText extends StatelessWidget {
  const SnugText(this.text, {required this.style, super.key});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _fitted(box.maxWidth, Directionality.of(context), MediaQuery.textScalerOf(context)),
    ),
  );

  TextStyle _fitted(double room, TextDirection direction, TextScaler scaler) {
    final size = style.fontSize ?? 16;
    final ways = [
      style,
      for (final width in const [92.0, 84.0, 76.0]) style.vary(width: width),
      style.vary(width: 75).copyWith(fontSize: size * .88),
    ];
    for (final way in ways) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: way),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final fits = painter.width <= room;
      painter.dispose();
      if (fits) return way;
    }
    return ways.last;
  }
}
