import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import 'gear_art.dart';
import 'gear_look.dart';

/// A thing from the packing list, as it stands in the list. Once it is in the
/// bag only its shape is left behind.
class GearGlyph extends StatelessWidget {
  const GearGlyph(this.look, {this.gone = false, this.size = 50, super.key});

  final GearLook look;
  final bool gone;
  final double size;

  /// The part of a [size] square that the drawing takes up. Very long or very
  /// wide things are drawn stouter here, or there would be nothing to see.
  static Rect frame(GearLook look, double size) {
    final natural = look.size;
    final ratio = (natural.width / natural.height).clamp(.34, 2.3);
    final box = ratio > 1 ? Size(size, size / ratio) : Size(size * ratio, size);
    return Alignment.center.inscribe(box, Offset.zero & Size.square(size));
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: gone ? 1 : 0),
      duration: Motion.quick,
      builder: (context, t, _) => CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(look, t, context.palette.line),
      ),
    ),
  );
}

/// The same drawing, placed anywhere.
abstract final class GearGlyphFrame {
  /// Where the drawing itself is when a [GearGlyph] covers [glyph].
  static Rect of(GearLook look, Rect glyph) =>
      GearGlyph.frame(look, glyph.width).shift(glyph.topLeft);
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.look, this.gone, this.trace);

  final GearLook look;
  final double gone;
  final Color trace;

  @override
  void paint(Canvas canvas, Size size) {
    final r = GearGlyph.frame(look, size.width);
    if (gone > 0) {
      canvas.saveLayer(
        r.inflate(4),
        Paint()..colorFilter = ColorFilter.mode(trace, BlendMode.srcIn),
      );
      paintGear(canvas, look, r);
      canvas.restore();
    }
    if (gone >= 1) return;
    if (gone <= 0) return paintGear(canvas, look, r);
    canvas.saveLayer(r.inflate(4), Paint()..color = Colors.black.withValues(alpha: 1 - gone));
    paintGear(canvas, look, r);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.look != look || old.gone != gone || old.trace != trace;
}
