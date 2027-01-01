import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';

/// Puts barrier tape across the top of [child] while the admin has drills
/// switched on, so that nobody takes a practice for an emergency or the other
/// way round.
class DrillFrame extends StatelessWidget {
  const DrillFrame({required this.isDrill, required this.child, super.key});

  final bool isDrill;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (isDrill) const _Tape(),
      Expanded(
        child: MediaQuery.removePadding(context: context, removeTop: isDrill, child: child),
      ),
    ],
  );
}

class _Tape extends StatelessWidget {
  const _Tape();

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: TrailTheme.bars(Palette.day),
    child: Semantics(
      label: 'Drill. Nothing here is a real emergency.',
      excludeSemantics: true,
      child: CustomPaint(
        painter: _TapePainter(context.palette.sun),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Space.gutter,
            MediaQuery.paddingOf(context).top + 6,
            Space.gutter,
            16,
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: Row(
              children: [
                Text('DRILL', style: Type.title.copyWith(color: StonePaint.ink)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nothing here is a real emergency',
                    style: Type.smallStrong.copyWith(color: StonePaint.ink, height: 1.15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Yellow, with a striped edge.
class _TapePainter extends CustomPainter {
  const _TapePainter(this.sun);

  final Color sun;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 8.0;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = sun)
      ..save()
      ..clipRect(Rect.fromLTWH(0, size.height - edge, size.width, edge));
    final ink = Paint()..color = StonePaint.ink;
    for (var x = -12.0; x < size.width; x += 24) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x, size.height),
          Offset(x + edge, size.height - edge),
          Offset(x + edge + 12, size.height - edge),
          Offset(x + 12, size.height),
        ], true),
        ink,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapePainter old) => old.sun != sun;
}
