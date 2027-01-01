import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';

/// The jacket of the walker at [place] in the group, so that a name in a list
/// and a figure on the ridge are seen to be the same person.
Color jacketOf(int place) => _jackets[place % _jackets.length];

const _jackets = [
  Color(0xFFD92F45),
  Color(0xFF2F7FB5),
  Color(0xFF2F8C5A),
  Color(0xFF8A4FA8),
  Color(0xFFE07B2E),
  Color(0xFF3C4E9E),
];

/// One of the group in front of a bit of sky.
class WalkerBadge extends StatelessWidget {
  const WalkerBadge(this.place, {this.size = 44, super.key});

  final int place;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipPath(
      clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 7)),
      child: CustomPaint(
        size: Size(size, size * 1.12),
        painter: _BadgePainter(jacketOf(place), context.palette),
      ),
    ),
  );
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter(this.jacket, this.c);

  final Color jacket;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = c.sunken)
      ..drawPath(
        Path()
          ..moveTo(0, h * .84)
          ..quadraticBezierTo(w * .5, h * .74, w, h * .80)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = c.line,
      );
    Landmarks.trekker(
      canvas,
      Light.at(9.5),
      Offset(w * .47, h * .81),
      h * .62,
      1.1,
      jacket: jacket,
    );
  }

  @override
  bool shouldRepaint(_BadgePainter old) => old.jacket != jacket || old.c != c;
}
