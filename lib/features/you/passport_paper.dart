import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The colours of the passport. It is an object, so like the milestones it
/// keeps them in the dark.
abstract final class BookPaint {
  static const paper = Color(0xFFF6F0E2);
  static const edge = Color(0xFFDDD3BC);
  static const ink = Color(0xFF1D2B36);
  static const inkSoft = Color(0xFF5E6A70);

  /// Lines printed into the paper.
  static const print = Color(0xFFBFC9B4);

  /// Lines the inside of the cover.
  static const endpaper = Color(0xFFD7E0DA);

  static const cover = Color(0xFF17303F);
  static const coverEdge = Color(0xFF0D2029);
  static const foil = Color(0xFFF0C04A);
}

/// Passport paper: cream, with contour lines printed into it instead of the
/// usual loops. [seed] moves the hills, so no two pages are alike.
void paintPaper(Canvas canvas, Rect area, {int seed = 1, Color paper = BookPaint.paper}) {
  canvas
    ..save()
    ..clipRect(area)
    ..drawRect(area, Paint()..color = paper);
  final random = math.Random(seed * 7 + 3);
  final hills = [
    for (var i = 0; i < 4; i++)
      (
        at: Offset(random.nextDouble() * 1.1 - .05, random.nextDouble() * 1.3 - .1),
        wide: .18 + random.nextDouble() * .22,
        tall: 30 + random.nextDouble() * 46,
      ),
  ];
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .9
    ..color = BookPaint.print.withValues(alpha: .62);
  const gap = 8.5;
  for (var y = -40.0; y < area.height + 90; y += gap) {
    final path = Path();
    for (var x = 0.0; x <= area.width + 7; x += 7) {
      final u = x / area.width, v = y / area.height;
      var lift = 0.0;
      for (final hill in hills) {
        final dx = (u - hill.at.dx) / hill.wide;
        final dy = (v - hill.at.dy) / (hill.wide * area.width / area.height);
        lift += hill.tall * math.exp(-(dx * dx + dy * dy));
      }
      final at = area.topLeft + Offset(x, y - lift);
      x == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(path, line);
  }
  canvas.restore();
}
