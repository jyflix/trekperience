import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import 'gear_art.dart';
import 'gear_look.dart';
import 'lesson_art.dart';

/// Drawings about people and what they carry.

/// Camp by camp: no more than 500 m higher each night, then a rest day.
void paintSleepingHeights(ArtPen pen, double t) {
  const nights = ['3,000 m', '3,500 m', '4,000 m', 'rest day', '4,500 m'];
  const level = [150.0, 120.0, 90.0, 90.0, 60.0];
  const wide = 64.0;
  final canvas = pen.canvas;
  final hill = Path()..moveTo(0, 190);
  for (var i = 0; i < nights.length; i++) {
    hill
      ..lineTo(i * wide + (i == 0 ? 0 : 8), level[i])
      ..lineTo((i + 1) * wide - 4, level[i]);
  }
  hill
    ..lineTo(320, 190)
    ..close();
  canvas.drawPath(hill, pen.fill(pen.earth));

  // A night at every camp, then on.
  const each = 1.6;
  final at = (t / each).clamp(0.0, nights.length - 1.0);
  final from = at.floor().clamp(0, nights.length - 2);
  final going = smoothstep(.35, .95, at - from);
  for (var i = 0; i < nights.length; i++) {
    final there = i <= from || (i == from + 1 && going >= 1);
    final foot = Offset(i * wide + 34, level[i] + 1);
    final up = i == 3 ? 0.0 : clamp01(there ? 1 : 0);
    if (up > 0) Landmarks.tent(canvas, ArtPen.light, foot, 32, const Color(0xFFF07F37), 0);
    pen.write(nights[i], foot.translate(0, 9), strong: there, alpha: there ? 1 : .75);
  }
  final x = lerp(from * wide + 48, (from + 1) * wide + 48, going);
  final ramp = clamp01((x - (from + 1) * wide + 4) / 12);
  final y = lerp(level[from], level[from + 1], ramp);
  Landmarks.trekker(canvas, ArtPen.light, Offset(x, y + 1), 36, going * 14);
}

/// Up, unwell, a halt, and down again.
void paintTurnBack(ArtPen pen, double t) {
  final canvas = pen.canvas;
  double ground(double x) => 168 - x * .30 - math.sin(x / 46) * 4;
  final hill = Path()..moveTo(0, 190);
  for (var x = 0.0; x <= 320; x += 8) {
    hill.lineTo(x, ground(x));
  }
  hill
    ..lineTo(320, 190)
    ..close();
  canvas.drawPath(hill, pen.fill(pen.earth));
  final up = smoothstep(0, 2.6, t), down = smoothstep(5.6, 8.8, t);
  final x = lerp(lerp(30, 196, up), 42, down);
  final foot = Offset(x, ground(x) + 1);
  final halted = t > 2.6 && t < 5.6;
  Landmarks.trekker(canvas, ArtPen.light, foot, 66, (up + down) * 30, faceRight: t < 5.6);
  if (!halted) return;
  // A head that spins.
  final show = smoothstep(2.6, 3, t) * (1 - smoothstep(5.2, 5.6, t));
  final head = foot.translate(8, -72);
  for (var i = 0; i < 3; i++) {
    final a = t * 3.4 + i * math.pi * 2 / 3;
    canvas.drawCircle(
      head + Offset(math.cos(a) * 19, math.sin(a) * 5),
      3.2,
      pen.fill(pen.c.warn.withValues(alpha: show)),
    );
  }
  pen.write('Stop here', head.translate(0, -26), strong: true, alpha: (show * 10).round() / 10);
}

/// Sweat goes out through the first layer, warmth turns back at the second,
/// and the weather ends at the third.
void paintLayers(ArtPen pen, double t) {
  final canvas = pen.canvas;
  const top = 8.0, foot = 138.0;
  const at = [104.0, 180.0, 264.0];
  const cloth = [Color(0xFF2F9C95), Color(0xFFE2733B), Color(0xFF2F6FB6)];
  const words = ['sweat\ngoes out', 'warmth\nstays in', 'wind, rain\nstay out'];
  canvas.drawRRect(
    RRect.fromLTRBAndCorners(
      0,
      top,
      50,
      foot,
      topRight: const Radius.circular(26),
      bottomRight: const Radius.circular(26),
    ),
    pen.fill(const Color(0xFFB98262)),
  );
  pen.write('you', const Offset(24, foot + 8));
  for (var i = 0; i < 3; i++) {
    final band = Path()..moveTo(at[i], top);
    for (var y = top; y <= foot; y += 5) {
      band.lineTo(at[i] + math.sin(y / 15 + t * 2 + i) * 2.4, y);
    }
    canvas.drawPath(band, pen.line(cloth[i], i == 1 ? 17 : 8));
    pen.write(words[i], Offset(at[i], foot + 8), strong: true);
  }
  // Drops, through the first and gone.
  for (var i = 0; i < 4; i++) {
    final u = (t / 3 + i * .27) % 1;
    final x = lerp(56, 156, u), y = 30.0 + i * 29;
    canvas.drawCircle(
      Offset(x, y),
      lerp(4.2, 2, u),
      pen.fill(const Color(0xFF4FA9DD).withValues(alpha: clamp01((1 - u) * 3))),
    );
  }
  // Warmth, back and forth between the body and the second.
  for (var i = 0; i < 3; i++) {
    final u = (t / 3 + .1 + i / 3) % 1;
    final out = u < .5;
    final x = out ? lerp(58, 162, u * 2) : lerp(162, 58, u * 2 - 1);
    final y = 42.0 + i * 31 + (out ? 0 : 7);
    final wave = Path()..moveTo(x - 9, y);
    for (var k = -9.0; k <= 9; k += 2) {
      wave.lineTo(x + k, y + math.sin(k * .7) * 2.6);
    }
    canvas.drawPath(
      wave,
      pen.line(const Color(0xFFF0A03A).withValues(alpha: clamp01(math.min(u, 1 - u) * 8)), 2.8),
    );
  }
  // Weather that gets no further.
  for (var i = 0; i < 4; i++) {
    final u = (t / 1.5 + i * .29) % 1;
    final y = 26.0 + i * 31;
    final hit = clamp01(u * 1.7), off = clamp01(u * 1.7 - 1);
    final x = lerp(330, 276, hit) + off * 16;
    canvas.drawLine(
      Offset(x, y + off * 16),
      Offset(x + lerp(18, 7, off), y + off * 20 - (1 - off) * 4),
      pen.line(pen.c.inkFaint.withValues(alpha: 1 - off), 2.6),
    );
  }
}

/// What goes where, and in which order.
void paintLoading(ArtPen pen, double t) {
  final canvas = pen.canvas;
  const bag = Rect.fromLTRB(62, 14, 168, 184);
  final shell = RRect.fromRectAndRadius(bag, const Radius.circular(20));
  canvas
    // The shoulder strap says which side is your back.
    ..drawPath(
      Path()
        ..moveTo(66, 42)
        ..cubicTo(26, 48, 28, 118, 64, 138),
      pen.line(const Color(0xFF22313C), 8),
    )
    ..drawRRect(shell, pen.fill(const Color(0xFF16232C)))
    ..drawRRect(shell, pen.line(const Color(0xFFFFC426), 7));
  pen.write('your\nback', const Offset(18, 8));

  const heavy = GearLook(GearShape.dabba, Color(0xFFB9C3C9));
  const things = <(double, GearLook, Rect)>[
    (.2, GearLook(GearShape.roll, Color(0xFFE2733B)), Rect.fromLTRB(72, 142, 158, 177)),
    (1.5, heavy, Rect.fromLTRB(71, 84, 109, 139)),
    (2.8, GearLook(GearShape.fold, Color(0xFF2F9C95)), Rect.fromLTRB(114, 114, 158, 139)),
    (3.2, GearLook(GearShape.fold, Color(0xFF8A5BB0)), Rect.fromLTRB(114, 86, 158, 111)),
    (4.5, GearLook(GearShape.sack, Color(0xFF2F73BD)), Rect.fromLTRB(74, 44, 118, 81)),
    (4.9, GearLook(GearShape.packet, Color(0xFFD9468F)), Rect.fromLTRB(124, 48, 152, 82)),
  ];
  for (final (start, look, place) in things) {
    final fall = Curves.bounceOut.transform(clamp01((t - start) / .75));
    if (t < start) continue;
    canvas
      ..save()
      ..clipRect(const Rect.fromLTRB(0, 0, 320, 190));
    paintGear(canvas, look, place.shift(Offset(0, (1 - fall) * -(place.bottom + 10))));
    canvas.restore();
  }
  const labels = <(double, String, double)>[
    (.2, 'Sleeping bag', 160),
    (1.5, 'Heavy things', 112),
    (2.8, 'Light clothes', 88),
    (4.5, 'Rain gear and snacks', 54),
  ];
  for (final (start, text, y) in labels) {
    final show = (smoothstep(start + .4, start + .9, t) * 10).round() / 10;
    if (show <= 0) continue;
    final from = text.startsWith('Heavy') ? 106.0 : 160.0;
    canvas
      ..drawCircle(Offset(from, y), 3, pen.fill(pen.c.sun.withValues(alpha: show)))
      ..drawLine(
        Offset(from, y),
        Offset(182, y),
        pen.line(pen.c.inkFaint.withValues(alpha: show), 1.4),
      );
    pen.write(text, Offset(188, y), strong: true, align: Alignment.centerLeft, alpha: show);
  }
}

/// A boot that comes down heel first, again and again.
void paintHeel(ArtPen pen, double t) {
  final canvas = pen.canvas;
  const slope = .36;
  double ground(double x) => 74 + x * slope;
  // One step each time round; the hill slides by underneath.
  const long = 92.0;
  final swing = Motion.cross.transform(clamp01(t / 1.1));
  final sunk = smoothstep(1, 1.35, t);
  final move = smoothstep(1.9, 3.1, t) * long;
  const heel = 176.0;
  final snow = Path()..moveTo(0, 190);
  for (var x = 0.0; x <= 320; x += 2) {
    var y = ground(x);
    for (var k = -3; k <= 1; k++) {
      final print = heel - move + k * long + (k == 1 ? long : 0);
      final deep = k == 0 ? sunk : (k < 0 ? 1.0 : 0.0);
      final into = x - print + 6;
      if (into > 0 && into < 46) y += deep * 15 * (1 - into / 46);
    }
    snow.lineTo(x, y);
  }
  snow
    ..lineTo(320, 190)
    ..close();
  // The boot leaves with the hill, and the next one comes from behind.
  final leaving = smoothstep(1.7, 2, t);
  final x = lerp(heel - 120, heel, swing) - move;
  final lift = math.sin(swing * math.pi) * 34 + leaving * 120;
  canvas
    ..save()
    ..translate(x, ground(x) + sunk * 13 - lift)
    ..rotate(lerp(.15, slope - .52 + sunk * .16, swing));
  _boot(pen);
  canvas
    ..restore()
    ..drawPath(snow, pen.fill(pen.snow));
  // Crumbs of snow.
  final fly = clamp01((t - 1.02) / .6);
  if (fly > 0 && fly < 1) {
    for (var i = 0; i < 7; i++) {
      final at = Offset(
        heel - 8 - i * 5.0 * fly - 4,
        ground(heel) - math.sin(fly * math.pi) * (10 + i * 3.5) + fly * 6,
      );
      canvas.drawCircle(at, 2.6, pen.fill(pen.snow));
    }
  }
  pen.write('Heel first', const Offset(232, 40), strong: true);
}

/// A hiking boot with its heel at the origin, toes to the right.
void _boot(ArtPen pen) {
  final canvas = pen.canvas;
  final leather = Path()
    ..moveTo(-6, -8)
    ..lineTo(-7, -72)
    ..lineTo(33, -74)
    ..cubicTo(34, -46, 40, -38, 62, -33)
    ..cubicTo(80, -29, 86, -20, 84, -8)
    ..close();
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(-8, -72, 35, -92), const Radius.circular(8)),
      pen.fill(const Color(0xFFD9468F)),
    )
    ..drawPath(leather, pen.fill(const Color(0xFF9A5B33)))
    ..drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(-10, -10, 88, 2), const Radius.circular(5)),
      pen.fill(const Color(0xFF26333D)),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(-9, -78, 36, -66), const Radius.circular(6)),
      pen.fill(const Color(0xFF6F3F22)),
    );
  for (var i = 0; i < 4; i++) {
    canvas.drawLine(
      Offset(23 + i * 7.0, -58 + i * 9.0),
      Offset(36 + i * 8.0, -62 + i * 9.5),
      pen.line(const Color(0xFFF6E3C0), 2.6),
    );
  }
}
