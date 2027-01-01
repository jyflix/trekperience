import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';

/// A person as a milestone too small for texture: the arch, the slab and the
/// cap.
class MiniStone extends StatelessWidget {
  const MiniStone({this.cap, this.size = const Size(20, 26), super.key});

  /// Null for bare stone.
  final Color? cap;
  final Size size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size,
    painter: _MiniPainter(cap: cap, palette: context.palette),
  );
}

class _MiniPainter extends CustomPainter {
  const _MiniPainter({required this.cap, required this.palette});

  final Color? cap;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) => paintMiniStone(
    canvas,
    Offset.zero & size,
    cap: cap ?? palette.line,
    palette: palette,
    paint: cap == null ? 0 : 1,
  );

  @override
  bool shouldRepaint(_MiniPainter old) => old.cap != cap || old.palette != palette;
}

/// The same for anyone who paints many at once. [paint] says how much of the
/// paint is on, 0-1.
void paintMiniStone(
  Canvas canvas,
  Rect at, {
  required Color cap,
  required Palette palette,
  double paint = 1,
}) {
  final shape = const StoneBorder(foot: 2.5).getOuterPath(at);
  final bare = palette.night ? const Color(0xFF31434F) : const Color(0xFFC9D2D5);
  canvas.drawPath(shape, Paint()..color = Color.lerp(bare, const Color(0xFFFBFAF5), paint)!);
  if (paint > 0) {
    canvas
      ..save()
      ..clipPath(shape)
      ..drawRect(
        Rect.fromLTWH(at.left, at.top, at.width, at.height * .42 * paint),
        // An admin's black cap would vanish into the dark theme.
        Paint()..color = palette.night && cap.computeLuminance() < .04 ? Colors.black : cap,
      )
      ..restore();
  }
  canvas.drawPath(
    shape,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = palette.night
          ? const Color(0xFF071219)
          : const Color(0xFF50606B).withValues(alpha: .35 + .25 * paint),
  );
}
