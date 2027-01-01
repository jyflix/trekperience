import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'gear_art.dart';
import 'gear_look.dart';

/// The things that keep their shape. Called by [paintGear] only.
void paintHardGear(GearPen pen, GearShape shape, Rect r) => switch (shape) {
  GearShape.cap => _cap(pen, r),
  GearShape.glasses => _glasses(pen, r),
  GearShape.boots => _boots(pen, r),
  GearShape.sandals => _sandals(pen, r),
  GearShape.spikes => _spikes(pen, r),
  GearShape.poles => _poles(pen, r),
  GearShape.bottles => _bottles(pen, r),
  GearShape.dabba => _dabba(pen, r),
  GearShape.tablets => _tablets(pen, r),
  GearShape.sachets => _sachets(pen, r),
  GearShape.kit => _kit(pen, r),
  GearShape.whistle => _whistle(pen, r),
  GearShape.foil => _foil(pen, r),
  GearShape.lamp => _lamp(pen, r),
  GearShape.oximeter => _oximeter(pen, r),
  GearShape.papers => _papers(pen, r),
  GearShape.zipBag => _zipBag(pen, r),
  GearShape.tube => _tube(pen, r),
  _ => _bank(pen, r),
};

/// Off-white, so that it still shows on a white page.
const _white = Color(0xFFEDF2F4);

void _cap(GearPen p, Rect r) {
  final w = r.width, h = r.height;
  p
    ..fill(
      Path()
        ..moveTo(r.left + w * .46, r.top + h * .74)
        ..quadraticBezierTo(r.left + w * .8, r.top + h * .62, r.right, r.bottom - h * .04)
        ..quadraticBezierTo(
          r.left + w * .7,
          r.bottom + h * .02,
          r.left + w * .36,
          r.bottom - h * .1,
        )
        ..close(),
      p.dark,
    )
    ..fill(
      Path()
        ..moveTo(r.left, r.top + h * .86)
        ..cubicTo(
          r.left + w * .0,
          r.top - h * .1,
          r.left + w * .68,
          r.top - h * .1,
          r.left + w * .70,
          r.top + h * .8,
        )
        ..quadraticBezierTo(r.left + w * .34, r.top + h * 1.0, r.left, r.top + h * .86)
        ..close(),
      p.color,
    )
    ..line(
      Path()
        ..moveTo(r.left + w * .36, r.top + h * .1)
        ..quadraticBezierTo(r.left + w * .46, r.top + h * .4, r.left + w * .44, r.top + h * .88),
      p.dark,
      math.max(.7, h * .05),
    )
    ..oval(Rect.fromCircle(center: r.at(.35, .08), radius: h * .08), p.light);
}

void _glasses(GearPen p, Rect r) {
  final lens = r.width * .43;
  for (final (i, l) in [r.left, r.right - lens].indexed) {
    final glass = Rect.fromLTWH(l, r.top + r.height * .08, lens, r.height * .88);
    p
      ..box(glass, r.height * .36, p.deep)
      ..box(glass.deflate(r.height * .09), r.height * .28, i == 0 ? p.color : p.dark)
      ..stroke(glass.at(.26, .62), glass.at(.48, .26), p.light, math.max(.8, r.height * .10));
  }
  p.stroke(r.at(.42, .30), r.at(.58, .30), p.deep, math.max(1, r.height * .16));
}

void _boots(GearPen p, Rect r) {
  for (final (i, shift) in const [.20, .0].indexed) {
    final b = r.part(shift, i == 0 ? 0 : .06, shift + .80, i == 0 ? .94 : 1);
    final w = b.width, h = b.height;
    final upper = Path()
      ..moveTo(b.left + w * .05, b.top)
      ..lineTo(b.left + w * .46, b.top + h * .02)
      ..quadraticBezierTo(b.left + w * .48, b.top + h * .40, b.left + w * .72, b.top + h * .50)
      ..quadraticBezierTo(b.right - w * .01, b.top + h * .58, b.right, b.top + h * .84)
      ..lineTo(b.left + w * .02, b.top + h * .84)
      ..quadraticBezierTo(b.left + w * .08, b.top + h * .4, b.left + w * .05, b.top)
      ..close();
    p
      ..fill(upper, i == 0 ? p.dark : p.color)
      ..box(b.part(.02, -.02, .49, .13), h * .05, i == 0 ? p.color : p.light)
      ..fill(
        Path()
          ..moveTo(b.left + w * .76, b.top + h * .52)
          ..quadraticBezierTo(b.right, b.top + h * .58, b.right, b.top + h * .84)
          ..lineTo(b.left + w * .70, b.top + h * .84)
          ..close(),
        p.deep,
      )
      ..box(b.part(0, .82, 1.02, 1), h * .05, GearPen.ink);
    for (var k = 0; k < 4; k++) {
      final y = .20 + k * .10;
      p.stroke(
        b.at(.34, y),
        b.at(.50 + k * .035, y + .05),
        const Color(0xFFF3D9A6),
        math.max(.8, h * .04),
      );
    }
  }
}

void _sandals(GearPen p, Rect r) {
  for (final v in const [.0, .5]) {
    final sole = r.part(0, v, 1, v + .48);
    p
      ..box(sole, sole.height * .5, p.deep)
      ..box(sole.deflate(sole.height * .12), sole.height * .4, p.light)
      ..stroke(sole.at(.58, .1), sole.at(.80, .9), GearPen.ink, sole.height * .22)
      ..stroke(sole.at(.58, .9), sole.at(.80, .1), GearPen.ink, sole.height * .22)
      ..stroke(sole.at(.22, .08), sole.at(.22, .92), GearPen.ink, sole.height * .2);
  }
}

void _spikes(GearPen p, Rect r) {
  final w = r.width, h = r.height;
  final ring = r.part(.03, .05, .97, .62);
  p
    ..line(Path()..addOval(ring.shift(Offset(0, h * .05))), p.dark, h * .15)
    ..line(Path()..addOval(ring), p.color, h * .13);
  final chain = Path()..moveTo(r.left + w * .08, r.top + h * .44);
  for (var i = 1; i <= 8; i++) {
    chain.lineTo(r.left + w * (.08 + i * .105), r.top + h * (i.isOdd ? .74 : .50));
  }
  p.line(chain, const Color(0xFFC9D3D8), math.max(.8, h * .06));
  for (var i = 0; i < 4; i++) {
    final x = r.left + w * (.185 + i * .21);
    p.fill(
      Path()
        ..moveTo(x - w * .05, r.top + h * .70)
        ..lineTo(x + w * .05, r.top + h * .70)
        ..lineTo(x, r.bottom)
        ..close(),
      const Color(0xFFE4EBEE),
    );
  }
}

/// A pair, strapped together, points down.
void _poles(GearPen p, Rect r) {
  final w = r.width, h = r.height, long = math.max(w, 1.0);
  for (final (u, drop) in const [(.28, .0), (.74, .025)]) {
    final x = r.left + w * u, top = r.top + h * drop;
    p
      ..stroke(
        Offset(x, top + h * .10),
        Offset(x, r.bottom - long * .1),
        const Color(0xFFB9C6CD),
        long * .16,
      )
      ..stroke(
        Offset(x, top + h * .48),
        Offset(x, top + h * .56),
        const Color(0xFFD63F3A),
        long * .24,
      )
      ..stroke(Offset(x, top + long * .2), Offset(x, top + h * .15), p.deep, long * .34)
      ..oval(
        Rect.fromCenter(
          center: Offset(x, r.bottom - h * .055),
          width: long * .62,
          height: long * .24,
        ),
        p.dark,
      );
  }
}

/// Two one-litre bottles, one behind the other.
void _bottles(GearPen p, Rect r) {
  for (final (i, l) in const [.34, .0].indexed) {
    final b = r.part(l, i == 0 ? .0 : .05, l + .66, 1);
    final blue = i == 0 ? p.dark : p.color;
    p
      ..box(b.part(.28, 0, .72, .12), b.width * .08, GearPen.ink)
      ..box(b.part(.02, .10, .98, 1), b.width * .24, blue)
      ..box(b.part(.16, .20, .30, .88), b.width * .07, Colors.white.withValues(alpha: .45))
      ..box(b.part(.02, .46, .98, .62), 0, Color.lerp(blue, Colors.white, .72)!);
  }
}

/// The steel lunch box everyone's mother has: two tiers and a clamp.
void _dabba(GearPen p, Rect r) {
  final h = r.height;
  p
    ..line(
      Path()
        ..moveTo(r.left + r.width * .07, r.top + h * .62)
        ..lineTo(r.left + r.width * .07, r.top + h * .16)
        ..quadraticBezierTo(r.center.dx, r.top - h * .12, r.right - r.width * .07, r.top + h * .16)
        ..lineTo(r.right - r.width * .07, r.top + h * .62),
      p.deep,
      math.max(1, r.width * .06),
    )
    ..box(r.part(.10, .14, .90, .34), h * .09, p.light);
  for (final t in const [.28, .64]) {
    final tier = r.part(.06, t, .94, t + .36);
    p
      ..box(tier, h * .05, p.color)
      ..box(tier.part(.66, 0, 1, 1), h * .05, p.dark)
      ..box(tier.part(.10, .12, .20, .88), h * .03, _white)
      ..box(tier.part(-.02, 0, 1.02, .16), h * .02, p.light);
  }
}

void _tablets(GearPen p, Rect r) {
  p
    ..box(r.part(.18, 0, .82, .22), r.width * .08, _white)
    ..box(r.part(.04, .18, .96, 1), r.width * .2, p.color)
    ..box(r.part(.04, .40, .96, .82), 0, _white)
    ..fill(
      Path()
        ..moveTo(r.center.dx, r.top + r.height * .45)
        ..quadraticBezierTo(
          r.right - r.width * .2,
          r.top + r.height * .7,
          r.center.dx,
          r.top + r.height * .77,
        )
        ..quadraticBezierTo(
          r.left + r.width * .2,
          r.top + r.height * .7,
          r.center.dx,
          r.top + r.height * .45,
        ),
      p.color,
    );
}

void _sachets(GearPen p, Rect r) {
  for (final (i, l) in const [.28, .0].indexed) {
    final s = r.part(l, i == 0 ? 0 : .10, l + .72, i == 0 ? .9 : 1);
    p
      ..box(s, s.width * .06, i == 0 ? const Color(0xFFDDE8EE) : _white)
      ..box(s.part(0, .0, 1, .14), s.width * .04, i == 0 ? p.dark : p.color)
      ..box(s.part(.16, .36, .84, .50), 1, p.color)
      ..box(s.part(.16, .58, .64, .68), 1, p.light);
  }
}

void _kit(GearPen p, Rect r) {
  final h = r.height;
  p
    ..line(
      Path()..addRRect(RRect.fromRectAndRadius(r.part(.34, .0, .66, .3), Radius.circular(h * .08))),
      p.deep,
      math.max(1, h * .08),
    )
    ..box(r.part(0, .14, 1, 1), h * .18, p.color)
    ..box(r.part(0, .74, 1, 1), h * .18, p.dark)
    ..box(r.part(0, .72, 1, .84), 0, p.dark)
    ..box(r.part(.40, .30, .60, .84), h * .03, _white)
    ..box(Rect.fromCenter(center: r.at(.5, .57), width: h * .54, height: h * .19), h * .03, _white);
}

void _whistle(GearPen p, Rect r) {
  final h = r.height;
  p
    ..box(r.part(.34, .12, 1, .52), h * .08, p.color)
    ..oval(Rect.fromLTWH(r.left, r.top + h * .06, h * .94, h * .94), p.color)
    ..oval(Rect.fromLTWH(r.left + h * .22, r.top + h * .28, h * .5, h * .5), p.dark)
    ..box(r.part(.52, .12, .64, .34), 0, p.deep)
    ..box(r.part(.86, .12, 1, .52), h * .06, p.dark);
}

/// A folded rescue blanket: silver one side, gold where it turns over.
void _foil(GearPen p, Rect r) {
  final w = r.width, h = r.height;
  p
    ..box(r, h * .10, p.color)
    ..fill(
      Path()
        ..moveTo(r.right, r.top)
        ..lineTo(r.right, r.top + h * .7)
        ..lineTo(r.left + w * .52, r.top)
        ..close(),
      const Color(0xFFE8B84B),
    );
  for (final (a, b) in const [(.0, .34), (.22, .62), (.46, .9)]) {
    p.fill(
      Path()
        ..moveTo(r.left + w * a, r.bottom)
        ..lineTo(r.left + w * b, r.top + h * .2)
        ..lineTo(r.left + w * (a + .16), r.bottom)
        ..close(),
      _white.withValues(alpha: .62),
    );
  }
}

void _lamp(GearPen p, Rect r) {
  final h = r.height;
  p
    ..line(Path()..addOval(r.part(.05, .06, .95, .74)), p.dark, h * .17)
    ..line(Path()..addArc(r.part(.05, .06, .95, .74), .3, math.pi - .6), p.color, h * .19)
    ..box(r.part(.28, .40, .72, 1), h * .14, GearPen.ink)
    ..oval(Rect.fromCircle(center: r.at(.5, .70), radius: h * .21), const Color(0xFFFFE08A))
    ..oval(Rect.fromCircle(center: r.at(.47, .66), radius: h * .09), _white);
}

void _oximeter(GearPen p, Rect r) {
  final screen = r.part(.12, .18, .74, .82);
  p
    ..box(r, r.height * .34, _white)
    ..box(r.part(.80, .1, 1, .9), r.height * .28, p.color)
    ..box(screen, r.height * .10, GearPen.ink)
    ..line(
      Path()
        ..moveTo(screen.left + screen.width * .08, screen.center.dy)
        ..lineTo(screen.left + screen.width * .34, screen.center.dy)
        ..lineTo(screen.left + screen.width * .46, screen.top + screen.height * .16)
        ..lineTo(screen.left + screen.width * .60, screen.bottom - screen.height * .14)
        ..lineTo(screen.left + screen.width * .70, screen.center.dy)
        ..lineTo(screen.right - screen.width * .08, screen.center.dy),
      const Color(0xFF7BE0A3),
      math.max(.8, r.height * .09),
    );
}

void _papers(GearPen p, Rect r) {
  final back = r.part(.14, 0, 1, .92), front = r.part(0, .07, .88, 1);
  p
    ..box(back, r.width * .05, p.dark)
    ..box(front, r.width * .05, p.color);
  for (final (v, u) in const [(.16, .78), (.32, .86), (.46, .62)]) {
    p.box(front.part(.12, v, u, v + .065), 1, const Color(0xFF7D8F9A));
  }
  p.line(
    Path()..addOval(Rect.fromCircle(center: front.at(.66, .76), radius: front.width * .17)),
    const Color(0xFFC21E3A),
    math.max(.8, r.width * .05),
  );
}

/// A clear bag you can see the trowel through.
void _zipBag(GearPen p, Rect r) {
  p
    ..box(r, r.height * .10, Color.lerp(p.color, Colors.white, .66)!)
    ..box(r.part(.08, .48, .46, .92), r.height * .05, _white)
    ..oval(r.part(.16, .58, .38, .84), const Color(0xFFD5DEE3))
    ..stroke(r.at(.60, .88), r.at(.72, .56), const Color(0xFF8D5A37), math.max(1.2, r.width * .08))
    ..fill(
      Path()
        ..moveTo(r.left + r.width * .66, r.top + r.height * .50)
        ..lineTo(r.left + r.width * .82, r.top + r.height * .60)
        ..lineTo(r.left + r.width * .88, r.top + r.height * .26)
        ..close(),
      const Color(0xFF7D8F9A),
    )
    ..box(r.part(0, .06, 1, .17), r.height * .03, p.color)
    ..box(r.part(.04, .22, .09, .9), r.height * .02, Colors.white.withValues(alpha: .8));
}

void _tube(GearPen p, Rect r) {
  p
    ..fill(
      Path()
        ..moveTo(r.left, r.top)
        ..lineTo(r.right, r.top)
        ..lineTo(r.right - r.width * .14, r.top + r.height * .78)
        ..lineTo(r.left + r.width * .14, r.top + r.height * .78)
        ..close(),
      _white,
    )
    ..box(r.part(0, 0, 1, .09), 0, p.dark)
    ..box(r.part(.10, .26, .90, .58), r.width * .06, p.color)
    ..box(r.part(.16, .78, .84, 1), r.width * .12, p.dark);
}

void _bank(GearPen p, Rect r) {
  p
    ..box(r, r.width * .18, p.color)
    ..box(r.part(.68, .04, .96, .96), r.width * .12, p.dark)
    ..box(r.part(.32, .05, .60, .11), r.width * .03, p.deep);
  for (var i = 0; i < 4; i++) {
    p.oval(
      Rect.fromCircle(center: r.at(.24, .44 + i * .13), radius: r.width * .07),
      i < 3 ? const Color(0xFF7BE0A3) : p.deep,
    );
  }
}
