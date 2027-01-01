import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import 'gear_art.dart';
import 'gear_look.dart';
import 'lesson_art.dart';

/// Drawings about water, weather and the ground.

const _water = Color(0xFF4FA9DD);
const _deep = Color(0xFF2F7FB5);

/// The sun goes over, the snow melts, and the stream comes up.
void paintRiverDay(ArtPen pen, double t) {
  final canvas = pen.canvas;
  final day = smoothstep(.3, 7, t);
  // The sun on its way from morning to late afternoon.
  final sky = Path()
    ..moveTo(36, 66)
    ..quadraticBezierTo(160, -30, 284, 46);
  for (final metric in sky.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += 10) {
      canvas.drawPath(metric.extractPath(d, d + 3), pen.line(pen.c.line, 2));
    }
    final at = metric.getTangentForOffset(metric.length * day)!.position;
    canvas
      ..drawCircle(at, 20, pen.fill(pen.c.sun.withValues(alpha: .25)))
      ..drawCircle(at, 13, pen.fill(pen.c.sun));
  }
  pen
    ..write('early morning', const Offset(4, 92), strong: day < .3, align: Alignment.topLeft)
    ..write('afternoon', const Offset(316, 72), strong: day > .7, align: Alignment.topRight);

  final level = lerp(168, 128, smoothstep(.25, .95, day));
  final water = Path()..moveTo(40, 190);
  for (var x = 40.0; x <= 280; x += 6) {
    water.lineTo(x, level + math.sin(x / 15 - t * 5) * lerp(1, 3, day));
  }
  water
    ..lineTo(280, 190)
    ..close();
  canvas
    ..drawPath(water, pen.fill(Color.lerp(_water, _deep, day)!))
    // The banks.
    ..drawPath(
      Path()
        ..moveTo(0, 190)
        ..lineTo(0, 116)
        ..lineTo(62, 118)
        ..cubicTo(88, 122, 84, 176, 112, 190)
        ..close(),
      pen.fill(pen.earth),
    )
    ..drawPath(
      Path()
        ..moveTo(320, 190)
        ..lineTo(320, 112)
        ..lineTo(254, 116)
        ..cubicTo(230, 120, 236, 176, 206, 190)
        ..close(),
      pen.fill(pen.earth),
    );
  // A pole to read the water by.
  for (var i = 0; i < 7; i++) {
    final y = 112.0 + i * 11;
    canvas.drawRect(
      Rect.fromLTWH(156, y, 8, 11),
      pen.fill(i.isEven ? const Color(0xFFCF2F3A) : const Color(0xFFF7F0DF)),
    );
  }
  canvas.drawRect(
    Rect.fromLTRB(150, level + 2, 170, 190),
    pen.fill(Color.lerp(_water, _deep, day)!.withValues(alpha: .6)),
  );
}

/// Facing the current with a pole in front, one foot at a time.
void paintCrossing(ArtPen pen, double t) {
  final canvas = pen.canvas;
  canvas.drawRect(const Rect.fromLTRB(0, 162, 320, 190), pen.fill(pen.earth));
  for (var i = 0; i < 9; i++) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(18 + i * 37.0, 165), width: 26 - (i % 3) * 5, height: 12),
      pen.fill(Color.lerp(pen.earth, pen.c.inkFaint, .35)!),
    );
  }
  // A foot moves, then waits until it stands.
  final step = (t / 2) % 1;
  final stride = (t ~/ 2) * math.pi + smoothstep(.1, .5, step) * math.pi;
  Landmarks.trekker(
    canvas,
    ArtPen.light,
    const Offset(188, 166),
    128,
    stride * .5,
    faceRight: false,
  );
  final surface = Path()..moveTo(0, 190);
  for (var x = 0.0; x <= 320; x += 5) {
    // It piles up a little against the legs.
    final heap = math.exp(-math.pow((x - 168) / 14, 2).toDouble()) * 7;
    surface.lineTo(x, 131 + math.sin(x / 19 - t * 4) * 2.2 - heap);
  }
  surface
    ..lineTo(320, 190)
    ..close();
  canvas.drawPath(surface, pen.fill(_water.withValues(alpha: .62)));
  for (var i = 0; i < 9; i++) {
    final x = ((i * 47 + t * 96) % 380) - 30;
    final y = 143.0 + (i * 17) % 38;
    canvas.drawLine(
      Offset(x, y),
      Offset(x + 20, y),
      pen.line(Colors.white.withValues(alpha: .75), 2.2),
    );
  }
  final arrow = pen.line(pen.c.ink, 2.6);
  canvas
    ..drawLine(const Offset(24, 98), const Offset(82, 98), arrow)
    ..drawLine(const Offset(82, 98), const Offset(73, 91), arrow)
    ..drawLine(const Offset(82, 98), const Offset(73, 105), arrow);
  pen.write(
    'The water comes\nfrom here',
    const Offset(20, 58),
    align: Alignment.topLeft,
    strong: true,
  );
}

/// Light finds its way through cloud and up again from the snow.
void paintGlare(ArtPen pen, double t) {
  final canvas = pen.canvas;
  canvas
    ..drawCircle(const Offset(84, 36), 24, pen.fill(pen.c.sun))
    ..drawPath(
      Path()
        ..moveTo(0, 190)
        ..lineTo(0, 158)
        ..quadraticBezierTo(150, 138, 320, 164)
        ..lineTo(320, 190)
        ..close(),
      pen.fill(pen.snow),
    );
  // Down and up again, as one bent ray.
  for (var i = 0; i < 4; i++) {
    final down = Offset(98 + i * 30.0, 150 - (i == 1 || i == 2 ? 2 : 0));
    final ray = Path()
      ..moveTo(74 + i * 15.0, 62)
      ..lineTo(down.dx, down.dy)
      ..lineTo(236 + i * 9.0, 92);
    for (final metric in ray.computeMetrics()) {
      for (var d = (t * 46) % 15 - 15; d < metric.length; d += 15) {
        canvas.drawPath(
          metric.extractPath(math.max(0, d), d + 8),
          pen.line(pen.c.night ? pen.c.sun : const Color(0xFFD08A00), 2.6),
        );
      }
    }
  }
  final cloud = Path()
    ..addOval(const Rect.fromLTRB(44, 34, 100, 74))
    ..addOval(const Rect.fromLTRB(78, 20, 142, 74))
    ..addOval(const Rect.fromLTRB(116, 38, 172, 74))
    ..addRRect(RRect.fromLTRBR(52, 52, 164, 74, const Radius.circular(11)));
  canvas.drawPath(
    cloud,
    pen.fill(
      (pen.c.night ? const Color(0xFF6D8494) : const Color(0xFFB9C7D1)).withValues(alpha: .93),
    ),
  );
  paintGear(
    canvas,
    GearLook(GearShape.glasses, pen.c.night ? const Color(0xFF8FA6B8) : const Color(0xFF26333D)),
    const Rect.fromLTRB(212, 56, 296, 96),
  );
  pen
    ..write('UV light', const Offset(196, 20), align: Alignment.topLeft, strong: true)
    ..write('snow', const Offset(160, 168), color: const Color(0xFF3A4E5C), strong: true);
}

/// The three colours of a warning, and where trekking stops.
void paintWarnings(ArtPen pen, double t) {
  const lamps = <(double, Color, String)>[
    (54, Color(0xFFFFC426), 'Watch'),
    (160, Color(0xFFF0822E), 'Be prepared'),
    (266, Color(0xFFD02638), 'Take action'),
  ];
  final canvas = pen.canvas;
  for (final (i, (x, color, word)) in lamps.indexed) {
    final on = smoothstep(.3 + i * 1.5, .8 + i * 1.5, t);
    final beat = on * (1 + math.sin((t - i * 1.5) * 4) * .06);
    final at = Offset(x, 62);
    canvas
      ..drawCircle(at, 46 * beat, pen.fill(color.withValues(alpha: .2 * on)))
      ..drawCircle(at, 32, pen.fill(Color.lerp(pen.earth, color, on)!));
    // A drop more for every step, so that it can be read without colour.
    for (var k = 0; k <= i; k++) {
      final drop = at.translate((k - i / 2) * 14, 0);
      canvas.drawPath(
        Path()
          ..moveTo(drop.dx, drop.dy - 10)
          ..quadraticBezierTo(drop.dx + 9, drop.dy + 3, drop.dx, drop.dy + 8)
          ..quadraticBezierTo(drop.dx - 9, drop.dy + 3, drop.dx, drop.dy - 10),
        pen.fill(Color.lerp(pen.c.inkFaint, i == 2 ? Colors.white : const Color(0xFF1C1500), on)!),
      );
    }
    pen.write(word, Offset(x, 110), strong: true);
  }
  final stop = (smoothstep(4.8, 5.4, t) * 10).round() / 10;
  if (stop <= 0) return;
  canvas.drawPath(
    Path()
      ..moveTo(118, 136)
      ..lineTo(118, 144)
      ..lineTo(308, 144)
      ..lineTo(308, 136),
    pen.line(pen.c.danger.withValues(alpha: stop), 2.6),
  );
  pen.write('Do not trek', const Offset(213, 153), color: pen.c.danger, strong: true, alpha: stop);
}

/// Seventy paces from the water, counted.
void paintPaces(ArtPen pen, double t) {
  final canvas = pen.canvas;
  final walk = smoothstep(.2, 4.6, t);
  canvas.drawRect(const Rect.fromLTRB(0, 118, 320, 190), pen.fill(pen.earth));
  // The stream, at the left edge.
  final stream = Path()..moveTo(0, 118);
  stream
    ..lineTo(50, 118)
    ..cubicTo(38, 140, 60, 164, 44, 190)
    ..lineTo(0, 190)
    ..close();
  canvas.drawPath(stream, pen.fill(_water));
  for (var i = 0; i < 3; i++) {
    final y = 118 + (i * 25 + t * 22) % 72;
    canvas.drawLine(
      Offset(13 + i * 9.0, y),
      Offset(13 + i * 9.0, y + 9),
      pen.line(Colors.white.withValues(alpha: .7), 2),
    );
  }
  // Footprints, one for every fifth pace.
  final x = lerp(62, 232, walk);
  for (var i = 0; i < 14; i++) {
    final at = 70 + i * 12.2;
    if (at > x - 4) break;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(at, 146 + (i.isEven ? 0 : 7)), width: 8, height: 4.4),
      pen.fill(pen.c.inkFaint),
    );
  }
  final bend = smoothstep(4.8, 5.4, t);
  Landmarks.trekker(canvas, ArtPen.light, Offset(x, 147), 62, walk * 44);
  pen.write('${(walk * 70).round()} paces', Offset(lerp(62, 176, walk), 44), strong: true);
  if (bend <= 0) return;
  // The hole, cut open to show how deep it is.
  final deep = 30 * bend;
  canvas.drawPath(
    Path()
      ..moveTo(258, 140)
      ..lineTo(262, 140 + deep)
      ..lineTo(286, 140 + deep)
      ..lineTo(290, 140)
      ..close(),
    pen.fill(const Color(0xFF6B4F38)),
  );
  final rule = pen.line(pen.c.ink, 1.8);
  canvas
    ..drawLine(const Offset(300, 140), Offset(300, 140 + deep), rule)
    ..drawLine(const Offset(296, 140), const Offset(304, 140), rule)
    ..drawLine(Offset(296, 140 + deep), Offset(304, 140 + deep), rule);
  final show = (bend * 10).round() / 10;
  pen.write(
    '15 to 20 cm\ndeep',
    const Offset(318, 72),
    align: Alignment.topRight,
    strong: true,
    alpha: show,
  );
}

/// Heaps of cloud through a day: white, tall, and then rain.
void paintStorm(ArtPen pen, double t) {
  final canvas = pen.canvas;
  final day = clamp01((t - .2) / 6.4);
  final grow = smoothstep(.05, .62, day), dark = smoothstep(.55, .85, day);
  final white = pen.c.night ? const Color(0xFFC3D0DA) : const Color(0xFFC9D5DE);
  final grey = pen.c.night ? const Color(0xFF52687A) : const Color(0xFF5E7282);
  final cloud = Path();
  const at = Offset(206, 92);
  void puff(double dx, double dy, double r) => cloud.addOval(
    Rect.fromCircle(
      center: at.translate(dx * lerp(.75, 1, grow), dy * grow),
      radius: r * lerp(.55, 1, grow),
    ),
  );
  puff(-38, -2, 22);
  puff(-14, -10, 27);
  puff(14, -8, 27);
  puff(38, -2, 22);
  puff(-20, -38, 23);
  puff(8, -42, 25);
  puff(26, -32, 20);
  puff(0, -64, 20);
  final tint = Color.lerp(white, grey, dark)!;
  if (dark > 0) {
    final wet = pen.line(_water.withValues(alpha: dark), 2.4);
    for (var i = 0; i < 11; i++) {
      final fall = (t * 1.6 + i * .37) % 1;
      final drop = Offset(156 + i * 10.0 - fall * 8, 106 + fall * 46);
      canvas.drawLine(drop, drop.translate(-2, 10), wet);
    }
  }
  canvas.drawPath(cloud, pen.fill(tint));
  final flash = (t % 1.7) < .22 && dark >= 1;
  if (flash) {
    canvas.drawPath(
      Path()
        ..moveTo(212, 104)
        ..lineTo(199, 130)
        ..lineTo(209, 130)
        ..lineTo(200, 156)
        ..lineTo(222, 123)
        ..lineTo(211, 123)
        ..lineTo(220, 104)
        ..close(),
      pen.fill(pen.c.sun),
    );
  }
  // The ridge, with somebody who is down before it breaks.
  double ground(double x) => x < 196 ? 182 - (x / 196) * 30 : 152 + (x - 196) * .22;
  final ridge = Path()..moveTo(0, 190);
  for (var x = 0.0; x <= 320; x += 4) {
    ridge.lineTo(x, ground(x));
  }
  ridge
    ..lineTo(320, 190)
    ..close();
  canvas.drawPath(ridge, pen.fill(pen.earth));
  final down = smoothstep(.12, .66, day);
  final x = lerp(186, 46, down);
  Landmarks.trekker(
    canvas,
    ArtPen.light,
    Offset(x, ground(x) + 1),
    42,
    down * 36,
    faceRight: false,
  );
  for (final (i, word) in const ['morning', 'noon', 'afternoon'].indexed) {
    final now = (day * 2.99).floor() == i;
    pen.write(word, Offset(10, 12 + i * 21.0), strong: now, align: Alignment.topLeft);
    if (now) {
      canvas.drawCircle(Offset(3, 20 + i * 21.0), 2.6, pen.fill(pen.c.sun));
    }
  }
}

/// Still, smooth clouds over a peak, and the wind that makes them.
void paintLens(ArtPen pen, double t) {
  final canvas = pen.canvas;
  final rock = pen.c.night ? const Color(0xFF52687A) : const Color(0xFF93A4B1);
  canvas
    ..drawPath(
      Path()
        ..moveTo(52, 190)
        ..lineTo(128, 112)
        ..lineTo(160, 84)
        ..lineTo(198, 122)
        ..lineTo(268, 190)
        ..close(),
      pen.fill(rock),
    )
    ..drawPath(
      Path()
        ..moveTo(160, 84)
        ..lineTo(128, 112)
        ..lineTo(146, 110)
        ..lineTo(156, 119)
        ..lineTo(168, 108)
        ..lineTo(184, 114)
        ..lineTo(188, 112)
        ..close(),
      pen.fill(Colors.white),
    );
  // The wind runs up, over and down again.
  for (var i = 0; i < 5; i++) {
    final low = 92.0 - i * 18;
    final way = Path()..moveTo(-20, low + 20);
    for (var x = -20.0; x <= 340; x += 10) {
      way.lineTo(x, low + 20 - math.exp(-math.pow((x - 160) / 66, 2).toDouble()) * 34);
    }
    for (final metric in way.computeMetrics()) {
      for (var k = 0; k < 2; k++) {
        final d = ((t / 6 * (3 + i % 2) + i * .23 + k * .5) % 1) * metric.length;
        canvas.drawPath(
          metric.extractPath(d, d + 54),
          pen.line(pen.c.info.withValues(alpha: .55), 2.4),
        );
      }
    }
  }
  for (final (i, wide) in const [118.0, 92.0, 60.0].indexed) {
    final c = Offset(164, 62 - i * 15.0);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - wide / 2, c.dy)
        ..quadraticBezierTo(c.dx, c.dy - 20, c.dx + wide / 2, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + 7, c.dx - wide / 2, c.dy),
      pen.fill(pen.c.night ? const Color(0xFFC3D0DA) : const Color(0xFFB4C4D0)),
    );
  }
  pen.write('strong wind', const Offset(316, 8), strong: true, align: Alignment.topRight);
}
