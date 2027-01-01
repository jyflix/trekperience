import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp;

/// Draws the first [share] of [path]. Returns where the pen is, or null when it
/// is not on this line.
Offset? drawnPart(Canvas canvas, Path path, double share, Paint pen) {
  if (share <= 0) return null;
  if (share >= 1) {
    canvas.drawPath(path, pen);
    return null;
  }
  Offset? tip;
  for (final line in path.computeMetrics()) {
    final until = line.length * Curves.easeInOut.transform(share);
    canvas.drawPath(line.extractPath(0, until), pen);
    tip = line.getTangentForOffset(until)?.position;
  }
  return tip;
}

/// A line of writing and the middle of where it goes.
class Written {
  const Written(this.text, this.at);

  final TextPainter text;
  final Offset at;

  /// Writes the first [share] of it, left to right. Returns where the pen is.
  Offset? paint(Canvas canvas, double share) {
    if (share <= 0) return null;
    final corner = at - Offset(text.width / 2, text.height / 2);
    if (share >= 1) {
      text.paint(canvas, corner);
      return null;
    }
    final x = corner.dx + text.width * share;
    final lean = text.height * .18;
    canvas
      ..save()
      ..clipPath(
        Path()
          ..moveTo(corner.dx - 6, corner.dy - 4)
          ..lineTo(x + lean, corner.dy - 4)
          ..lineTo(x - lean, corner.dy + text.height + 4)
          ..lineTo(corner.dx - 6, corner.dy + text.height + 4)
          ..close(),
      );
    text.paint(canvas, corner);
    canvas.restore();
    // Up and down with the letters.
    return Offset(x, at.dy + math.sin(share * text.width * .32) * text.height * .2);
  }
}

/// Strung across the stone: prayer flags for the Himalaya, a toran of marigold
/// and mango leaves everywhere else. Returns where the pen is.
Offset? paintGarland(
  Canvas canvas,
  double t, {
  required double width,
  required double top,
  required bool isHimalayan,
}) {
  if (t <= 0) return null;
  double ropeAt(double x) => top + 12 * 4 * (x / width) * (1 - x / width);
  final rope = Path()..moveTo(7, ropeAt(7));
  for (var x = 12.0; x <= width - 7; x += 5) {
    rope.lineTo(x, ropeAt(x));
  }
  final tip = drawnPart(
    canvas,
    rope,
    clamp01(t * 2),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0xFF6B5B3C),
  );
  const count = 15;
  for (var i = 0; i < count; i++) {
    final x = lerp(22, width - 22, i / (count - 1));
    // Each one drops open just after the rope has passed.
    final open = Curves.easeOutBack.transform(clamp01((t * 1.6 - i / count * .8) * 2.4));
    if (open <= 0) continue;
    canvas
      ..save()
      ..translate(x, ropeAt(x))
      ..rotate((i.isEven ? .05 : -.04) * open)
      ..scale(1, open);
    isHimalayan ? _flag(canvas, i) : _toran(canvas, i);
    canvas.restore();
  }
  return tip;
}

/// Sky, wind, fire, water, earth: always in this order.
const _flags = [
  Color(0xFF2B5FA8),
  Color(0xFFFBFAF6),
  Color(0xFFC9303E),
  Color(0xFF2F7D4F),
  Color(0xFFE9AE22),
];

void _flag(Canvas canvas, int i) {
  const flag = Rect.fromLTWH(-8.5, 0, 17, 19);
  final color = _flags[i % 5];
  canvas
    ..drawRect(flag, Paint()..color = color)
    ..drawRect(
      flag,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = const Color(0x401D2B36),
    );
  final print = Paint()
    ..strokeWidth = 1
    ..color = const Color(0x501D2B36);
  for (final y in const [5.5, 8.5, 11.5, 14.5]) {
    canvas.drawLine(Offset(-5.5, y), Offset(5.5, y), print);
  }
}

void _toran(Canvas canvas, int i) {
  if (i.isOdd) {
    final leaf = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(7, 10, 0, 23)
      ..quadraticBezierTo(-7, 10, 0, 0);
    canvas
      ..drawPath(leaf, Paint()..color = const Color(0xFF3F7A3C))
      ..drawLine(
        const Offset(0, 3),
        const Offset(0, 19),
        Paint()
          ..strokeWidth = .8
          ..color = const Color(0xFF2B5A2C),
      );
    return;
  }
  for (final (y, r, color) in const [
    (5.0, 6.2, Color(0xFFF07F1F)),
    (5.0, 3.4, Color(0xFFFFA51F)),
    (15.0, 5.0, Color(0xFFFFB92B)),
    (15.0, 2.6, Color(0xFFF59A1C)),
  ]) {
    canvas.drawCircle(Offset(0, y), r, Paint()..color = color);
  }
}

/// A pencil with its point at [tip], held the way a right hand holds it.
void paintPencil(Canvas canvas, Offset tip) {
  canvas
    ..save()
    ..translate(tip.dx, tip.dy)
    ..rotate(-.72);
  final shadow = Paint()
    ..color = const Color(0x2E0E1D26)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  canvas
    ..drawRect(const Rect.fromLTWH(12, 3, 58, 9), shadow)
    ..drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(13, -4.5)
        ..lineTo(13, 4.5)
        ..close(),
      Paint()..color = const Color(0xFFE8C79A),
    )
    ..drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(4.6, -1.6)
        ..lineTo(4.6, 1.6)
        ..close(),
      Paint()..color = const Color(0xFF1D2B36),
    )
    ..drawRect(const Rect.fromLTWH(13, -4.5, 50, 3), Paint()..color = const Color(0xFFFFD45C))
    ..drawRect(const Rect.fromLTWH(13, -1.5, 50, 3), Paint()..color = const Color(0xFFFFC426))
    ..drawRect(const Rect.fromLTWH(13, 1.5, 50, 3), Paint()..color = const Color(0xFFDDA317))
    ..drawRect(const Rect.fromLTWH(63, -4.5, 5, 9), Paint()..color = const Color(0xFFB7C0C6))
    ..drawRRect(
      RRect.fromLTRBAndCorners(
        68,
        -4.5,
        76,
        4.5,
        topRight: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFD97A85),
    )
    ..restore();
}
