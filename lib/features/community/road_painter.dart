import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/light.dart';

/// The road or the railway bed the ride stands on.
class RoadPainter extends CustomPainter {
  const RoadPainter(this.light, {required this.rails});

  final Light light;
  final bool rails;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bed = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w + 6; x += 6) {
      bed.lineTo(x, 3 + math.sin(x * .05) * 1.2 + math.sin(x * .13) * .8);
    }
    bed
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(bed, Paint()..color = light.flat(rails ? _ballast : _verge));
    if (rails) return;
    canvas.drawRect(
      Rect.fromLTRB(0, 7, w, h),
      Paint()..color = light.flat(const Color(0xFF59656F)),
    );
    final paint = Paint()..color = light.lit(Matter.lime);
    for (var x = -6.0; x < w; x += 34) {
      canvas.drawRect(Rect.fromLTWH(x, 7 + (h - 7) * .36, 18, 2.2), paint);
    }
  }

  static const _ballast = Color(0xFF8D8579);
  static const _verge = Color(0xFF9B8B6C);

  @override
  bool shouldRepaint(RoadPainter old) => old.light != light || old.rails != rails;
}
