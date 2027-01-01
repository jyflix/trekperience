import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';

/// Whether words need the whole width of the screen, as on a small phone or
/// with large text. Then things that stand side by side go one above the
/// other.
bool isCramped(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) / 16 * 360 > MediaQuery.sizeOf(context).width;

/// A drawing, what it means, and an arrow to more of it.
class GlyphAndWords extends StatelessWidget {
  const GlyphAndWords({required this.glyph, required this.words, super.key});

  final Widget glyph;
  final List<Widget> words;

  @override
  Widget build(BuildContext context) {
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: words);
    final arrow = Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint, size: 22);
    return isCramped(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [glyph, arrow]),
              const SizedBox(height: 12),
              text,
            ],
          )
        : Row(
            children: [
              glyph,
              const SizedBox(width: 16),
              Expanded(child: text),
              const SizedBox(width: 6),
              arrow,
            ],
          );
  }
}
