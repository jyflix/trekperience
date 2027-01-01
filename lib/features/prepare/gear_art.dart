import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'gear_look.dart';
import 'gear_art_hard.dart';

/// Draws one thing from the packing list so that it fills [r].
///
/// The same drawing stands in the list, flies across the screen and lies in the
/// bag, so that what people tick is what they see land.
void paintGear(Canvas canvas, GearLook look, Rect r) {
  final pen = GearPen(canvas, look.color);
  switch (look.shape) {
    case GearShape.bag:
      _bag(pen, r);
    case GearShape.daypack:
      _daypack(pen, r);
    case GearShape.roll:
      _roll(pen, r);
    case GearShape.fold:
      _fold(pen, r);
    case GearShape.puff:
      _puff(pen, r);
    case GearShape.sack:
      _sack(pen, r);
    case GearShape.beanie:
      _beanie(pen, r);
    case GearShape.socks:
      _socks(pen, r);
    case GearShape.gaiters:
      _gaiters(pen, r);
    case GearShape.packet:
      _packet(pen, r);
    case GearShape.potli:
      _potli(pen, r);
    default:
      paintHardGear(pen, look.shape, r);
  }
}

/// A brush in one colour, with the lighter and darker mix of it that every
/// drawing needs. Light comes from the upper left, as on the milestones.
class GearPen {
  GearPen(this.canvas, this.color);

  final Canvas canvas;
  final Color color;

  late final Color dark = Color.lerp(color, const Color(0xFF0E1D26), .30)!;
  late final Color deep = Color.lerp(color, const Color(0xFF0E1D26), .55)!;
  late final Color light = Color.lerp(color, Colors.white, .30)!;

  static const ink = Color(0xFF1B2A35);

  void fill(Path path, Color color) => canvas.drawPath(path, Paint()..color = color);

  void box(Rect r, double radius, Color color) =>
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), Paint()..color = color);

  void oval(Rect r, Color color) => canvas.drawOval(r, Paint()..color = color);

  /// The side away from the light: an oval [shadow] that stays inside [body].
  void shade(Rect body, double radius, Rect shadow, double strength) {
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(body, Radius.circular(radius)));
    oval(shadow, dark.withValues(alpha: strength));
    canvas.restore();
  }

  void line(Path path, Color color, double width) => canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  void stroke(Offset a, Offset b, Color color, double width) => canvas.drawLine(
    a,
    b,
    Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
  );
}

/// A share of the way across and down a rectangle.
extension RectShare on Rect {
  Offset at(double u, double v) => Offset(left + width * u, top + height * v);

  Rect part(double l, double t, double r, double b) =>
      Rect.fromLTRB(left + width * l, top + height * t, left + width * r, top + height * b);
}

/// Something rolled up, seen from the side with its end towards us.
void _roll(GearPen p, Rect r) {
  final h = r.height;
  final end = Rect.fromLTWH(r.left, r.top, math.min(h * .62, r.width * .34), h);
  final body = Rect.fromLTRB(end.center.dx, r.top, r.right, r.bottom);
  p
    ..box(body, h * .34, p.color)
    ..box(body.part(.02, .62, 1, 1), h * .3, p.dark)
    ..box(body.part(.06, .10, .94, .24), h * .07, p.light);
  for (final u in const [.34, .74]) {
    p.box(Rect.fromLTWH(body.left + body.width * u, r.top, h * .10, h), h * .03, p.deep);
  }
  p
    ..oval(end, p.dark)
    ..oval(end.deflate(h * .045), p.light);
  final spiral = Path();
  for (var i = 0; i <= 26; i++) {
    final t = i / 26;
    final a = t * math.pi * 4.4, k = .40 * (1 - t) + .03;
    final at = end.center + Offset(math.cos(a) * end.width * k, math.sin(a) * end.height * k);
    i == 0 ? spiral.moveTo(at.dx, at.dy) : spiral.lineTo(at.dx, at.dy);
  }
  p.line(spiral, p.dark, math.max(.7, h * .045));
}

/// A folded garment: three thicknesses and a collar.
void _fold(GearPen p, Rect r) {
  final h = r.height, lap = h / 3;
  for (var i = 2; i >= 0; i--) {
    p.box(
      Rect.fromLTWH(
        r.left + i * r.width * .012,
        r.top + lap * i,
        r.width * (1 - i * .024),
        lap * 1.18,
      ),
      lap * .48,
      [p.light, p.color, p.dark][i],
    );
  }
  p
    ..box(r.part(.05, .17, .95, .36), lap * .2, p.color)
    ..line(
      Path()
        ..moveTo(r.left + r.width * .36, r.top + h * .05)
        ..quadraticBezierTo(r.center.dx, r.top + h * .26, r.left + r.width * .64, r.top + h * .05),
      p.dark,
      math.max(.8, h * .06),
    );
}

/// Down in quilted rolls, held by one strap.
void _puff(GearPen p, Rect r) {
  const lobes = 5;
  final w = r.width / lobes;
  for (var i = 0; i < lobes; i++) {
    final lobe = Rect.fromLTWH(
      r.left + w * i,
      r.top + (i.isEven ? 0 : r.height * .05),
      w + 1.2,
      r.height * (i.isEven ? 1 : .92),
    );
    p
      ..box(lobe, w * .5, Color.lerp(p.light, p.dark, i / lobes * .9 + .1)!)
      ..box(lobe.part(.18, .12, .42, .5), w * .2, Colors.white.withValues(alpha: .26));
  }
  p.box(r.part(.0, .56, 1, .68), r.height * .04, p.deep);
}

/// A stuff sack with its neck drawn shut.
void _sack(GearPen p, Rect r) {
  final w = r.width, h = r.height;
  final body = Path()
    ..moveTo(r.left + w * .38, r.top + h * .2)
    ..cubicTo(
      r.left + w * .06,
      r.top + h * .26,
      r.left - w * .02,
      r.top + h * .52,
      r.left,
      r.bottom - h * .16,
    )
    ..quadraticBezierTo(r.left + w * .01, r.bottom, r.left + w * .16, r.bottom)
    ..lineTo(r.right - w * .16, r.bottom)
    ..quadraticBezierTo(r.right - w * .01, r.bottom, r.right, r.bottom - h * .16)
    ..cubicTo(
      r.right + w * .02,
      r.top + h * .52,
      r.right - w * .06,
      r.top + h * .26,
      r.left + w * .62,
      r.top + h * .2,
    )
    ..close();
  final neck = Path()
    ..moveTo(r.left + w * .40, r.top + h * .22)
    ..lineTo(r.left + w * .30, r.top)
    ..lineTo(r.left + w * .44, r.top + h * .07)
    ..lineTo(r.left + w * .54, r.top)
    ..lineTo(r.left + w * .70, r.top + h * .04)
    ..lineTo(r.left + w * .60, r.top + h * .22)
    ..close();
  p
    ..fill(neck, p.dark)
    ..fill(body, p.color);
  p.canvas
    ..save()
    ..clipPath(body);
  p
    ..oval(r.part(.5, .1, 1.3, 1.2), p.dark)
    ..oval(r.part(.1, .24, .78, .98), p.color)
    ..line(
      Path()
        ..moveTo(r.left + w * .24, r.top + h * .44)
        ..quadraticBezierTo(
          r.left + w * .16,
          r.top + h * .62,
          r.left + w * .18,
          r.bottom - h * .14,
        ),
      p.light,
      math.max(1, h * .07),
    );
  p.canvas.restore();
  p
    ..box(r.part(.36, .17, .64, .27), h * .04, p.deep)
    ..oval(Rect.fromCircle(center: r.at(.68, .30), radius: h * .055), p.light);
}

/// A woollen cap with a bobble and a turned-up rim.
void _beanie(GearPen p, Rect r) {
  final dome = Path()
    ..moveTo(r.left + r.width * .08, r.top + r.height * .76)
    ..cubicTo(
      r.left + r.width * .06,
      r.top + r.height * .02,
      r.right - r.width * .06,
      r.top + r.height * .02,
      r.right - r.width * .08,
      r.top + r.height * .76,
    )
    ..close();
  p
    ..oval(Rect.fromCircle(center: r.at(.5, .14), radius: r.height * .14), p.light)
    ..fill(dome, p.color);
  for (final u in const [.30, .5, .70]) {
    p.line(
      Path()
        ..moveTo(r.at(.5, .24).dx, r.at(.5, .24).dy)
        ..quadraticBezierTo(
          r.at(u, .4).dx,
          r.at(u, .4).dy,
          r.at(u + (u - .5) * .3, .7).dx,
          r.at(0, .7).dy,
        ),
      p.dark,
      math.max(.7, r.height * .04),
    );
  }
  p
    ..box(r.part(.02, .66, .98, 1), r.height * .14, p.light)
    ..box(r.part(.02, .86, .98, 1), r.height * .07, p.color);
}

/// Three pairs, balled up.
void _socks(GearPen p, Rect r) {
  final d = math.min(r.height * 1.08, r.width / 2.4);
  for (var i = 0; i < 3; i++) {
    final c = Offset(r.left + d / 2 + (r.width - d) * i / 2, r.bottom - r.height * .48);
    final ball = Rect.fromCenter(center: c, width: d, height: r.height * .96);
    final tone = [p.color, const Color(0xFF6E7F8A), p.dark][i];
    p
      ..oval(ball, tone)
      ..oval(ball.part(.14, .10, .62, .5), Color.lerp(tone, Colors.white, .22)!)
      ..box(ball.part(.30, .02, .70, .34), d * .12, Color.lerp(tone, Colors.white, .62)!)
      ..box(ball.part(.34, .13, .66, .19), d * .02, tone);
  }
}

/// A pair that goes over boot and shin, with a strap below.
void _gaiters(GearPen p, Rect r) {
  for (final (i, l) in const [.0, .52].indexed) {
    final leg = r.part(l, 0, l + .48, 1);
    final cloth = Path()
      ..moveTo(leg.left + leg.width * .10, leg.top)
      ..lineTo(leg.right - leg.width * .06, leg.top)
      ..lineTo(leg.right, leg.bottom)
      ..lineTo(leg.left, leg.bottom)
      ..close();
    p
      ..fill(cloth, i == 0 ? p.light : p.color)
      ..box(leg.part(.06, .06, .96, .17), leg.height * .03, p.dark)
      ..stroke(leg.at(.5, .24), leg.at(.5, .84), p.dark, math.max(.8, leg.width * .08))
      ..box(leg.part(0, .84, 1, 1), leg.height * .05, p.deep);
  }
}

/// A snack packet with crimped ends.
void _packet(GearPen p, Rect r) {
  final tooth = r.height / 7;
  final edge = Path()..moveTo(r.left + tooth * .5, r.top);
  edge.lineTo(r.right - tooth * .5, r.top);
  for (var i = 0; i < 7; i++) {
    edge
      ..lineTo(r.right, r.top + tooth * (i + .5))
      ..lineTo(r.right - tooth * .5, r.top + tooth * (i + 1));
  }
  edge.lineTo(r.left + tooth * .5, r.bottom);
  for (var i = 6; i >= 0; i--) {
    edge
      ..lineTo(r.left, r.top + tooth * (i + .5))
      ..lineTo(r.left + tooth * .5, r.top + tooth * i);
  }
  p
    ..fill(edge..close(), p.color)
    ..box(r.part(.06, .74, .94, 1), 0, p.dark)
    ..box(r.part(.14, .0, .17, 1), 0, p.light)
    ..box(r.part(.83, .0, .86, 1), 0, p.dark)
    ..oval(r.part(.30, .16, .70, .76), const Color(0xFFFFE7B0))
    ..oval(r.part(.38, .34, .52, .58), const Color(0xFFA0663A))
    ..oval(r.part(.49, .28, .63, .52), const Color(0xFFC08A4E));
}

/// A cloth bundle with its corners knotted on top.
void _potli(GearPen p, Rect r) {
  final w = r.width, h = r.height;
  final knot = r.at(.5, .30);
  for (final side in const [-1.0, 1.0]) {
    p.fill(
      Path()
        ..moveTo(knot.dx, knot.dy)
        ..quadraticBezierTo(
          knot.dx + side * w * .12,
          r.top - h * .02,
          knot.dx + side * w * .36,
          r.top,
        )
        ..quadraticBezierTo(knot.dx + side * w * .30, r.top + h * .24, knot.dx, knot.dy + h * .04)
        ..close(),
      side < 0 ? p.light : p.color,
    );
  }
  final body = Path()
    ..moveTo(knot.dx, knot.dy - h * .02)
    ..cubicTo(
      r.left + w * .1,
      r.top + h * .36,
      r.left - w * .04,
      r.top + h * .7,
      r.left + w * .1,
      r.bottom - h * .04,
    )
    ..quadraticBezierTo(r.center.dx, r.bottom + h * .05, r.right - w * .1, r.bottom - h * .04)
    ..cubicTo(
      r.right + w * .04,
      r.top + h * .7,
      r.right - w * .1,
      r.top + h * .36,
      knot.dx,
      knot.dy - h * .02,
    )
    ..close();
  p.fill(body, p.color);
  p.canvas
    ..save()
    ..clipPath(body);
  p.oval(r.part(.55, .3, 1.3, 1.3), p.dark);
  final dot = math.max(.6, w * .032);
  for (var row = 0; row < 4; row++) {
    for (var i = 0; i < 6; i++) {
      p.oval(
        Rect.fromCircle(
          center: r.at(.06 + i * .18 + (row.isOdd ? .09 : 0), .46 + row * .15),
          radius: dot,
        ),
        const Color(0xFFFFF3DC),
      );
    }
  }
  p.canvas.restore();
  p.oval(Rect.fromCenter(center: knot, width: w * .2, height: h * .17), p.deep);
}

/// The rucksack as it looks in the list, before it is *the* rucksack.
void _bag(GearPen p, Rect r) {
  p
    ..line(
      Path()..addArc(r.part(.36, .0, .64, .22), math.pi, math.pi),
      p.deep,
      math.max(1, r.width * .06),
    )
    ..box(r.part(.10, .18, .90, 1), r.width * .18, p.color)
    ..shade(r.part(.10, .18, .90, 1), r.width * .18, r.part(.62, .0, 1.4, 1.1), .45)
    ..box(r.part(.22, .58, .78, .90), r.width * .08, p.dark)
    ..box(r.part(.04, .08, .96, .38), r.width * .13, p.light)
    ..box(r.part(.04, .28, .96, .38), r.width * .05, p.color);
  for (final u in const [.30, .66]) {
    p
      ..box(r.part(u, .30, u + .05, .56), 0, GearPen.ink)
      ..box(r.part(u - .03, .46, u + .08, .54), r.width * .02, GearPen.ink);
  }
}

void _daypack(GearPen p, Rect r) {
  p
    ..line(
      Path()..addArc(r.part(.34, .0, .66, .26), math.pi, math.pi),
      p.deep,
      math.max(.8, r.width * .07),
    )
    ..box(r.part(.04, .10, .96, 1), r.width * .26, p.color)
    ..shade(r.part(.04, .10, .96, 1), r.width * .26, r.part(.64, .0, 1.4, 1.1), .6)
    ..box(r.part(.18, .50, .82, .90), r.width * .12, p.light)
    ..box(r.part(.18, .56, .82, .60), 0, p.dark)
    ..line(
      Path()..addArc(r.part(.16, .18, .84, .72), math.pi * 1.08, math.pi * .84),
      p.deep,
      math.max(.7, r.width * .04),
    );
}
