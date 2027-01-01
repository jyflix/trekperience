import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp;
import 'gear_art.dart';
import 'gear_look.dart';
import 'rucksack_layout.dart';
import 'rucksack_motion.dart';

/// The colours a bag is drawn in: yellow once it is on the packed list, bare
/// canvas before that, as milestones are bare until they are reached.
@immutable
class _Cloth {
  const _Cloth(this.base, this.light, this.dark, this.deep);

  final Color base, light, dark, deep;

  static const yellow = _Cloth(
    Color(0xFFFFC426),
    Color(0xFFFFD970),
    Color(0xFFDC9C14),
    Color(0xFFA06D0A),
  );
  static const bareDay = _Cloth(
    Color(0xFFC9D2D5),
    Color(0xFFDFE5E7),
    Color(0xFFA9B5BA),
    Color(0xFF7F8D94),
  );
  static const bareNight = _Cloth(
    Color(0xFF3B4F5C),
    Color(0xFF4D6371),
    Color(0xFF2B3C47),
    Color(0xFF1C2A33),
  );
}

/// The rucksack, seen from the front with its side cut away.
class RucksackPainter extends CustomPainter {
  RucksackPainter(this.motion, {required this.night}) : super(repaint: motion);

  final RucksackMotion motion;
  final bool night;

  static const _web = Color(0xFF22313C);
  static const _inside = Color(0xFF16232C);

  static final _window = RRect.fromRectAndRadius(BagBox.window, const Radius.circular(13));
  static final _stitches = _dashed(Path()..addRRect(_window.inflate(5.5)));
  static const _mouth = Rect.fromLTRB(-57, -211, 57, -190);

  @override
  void paint(Canvas canvas, Size size) {
    final s = BagBox.scaleIn(size);
    final foot = BagBox.toBox(Offset.zero, size);
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(s);

    _shadow(canvas);
    final sag = motion.sag.value;
    final welcome = motion.welcome.value;
    canvas
      ..save()
      ..scale(1 + sag * .028 + welcome * .02, 1 - sag * .05 + welcome * .035);

    _place(canvas, GearPlace.side);
    _place(canvas, GearPlace.under);
    canvas.translate(0, motion.drop);
    _straps(canvas);
    final lid = motion.lid.value;
    final turn = lerp(-.12, math.pi, lid);
    if (math.cos(turn) > 0) _lid(canvas, turn);

    _wearing(canvas, _body);
    _place(canvas, GearPlace.pocket);
    _wearing(canvas, _pocket);
    _contents(canvas);
    _wearing(canvas, _front);
    _webbing(canvas);
    if (math.cos(turn) <= 0) _lid(canvas, turn);
    canvas.restore();

    _place(canvas, GearPlace.ground);
    canvas.restore();
  }

  // ------------------------------------------------------------------- cloth

  /// Paints a part in bare canvas, then in yellow as far as the colour has
  /// risen.
  void _wearing(Canvas canvas, void Function(Canvas canvas, _Cloth cloth) part) {
    final bare = night ? _Cloth.bareNight : _Cloth.bareDay;
    final t = clamp01(motion.colour.value);
    if (t < .995) part(canvas, bare);
    if (t <= .005) return;
    canvas.save();
    if (t < .995) {
      final y = lerp(6, -284, t);
      final wave = Path()..moveTo(-170, 20);
      for (var i = 0; i <= 20; i++) {
        final x = -170 + i * 15.0;
        wave.lineTo(x, y + math.sin(i * .9 + t * 9) * 5);
      }
      canvas.clipPath(
        wave
          ..lineTo(130, 20)
          ..close(),
      );
    }
    part(canvas, _Cloth.yellow);
    canvas.restore();
  }

  Path _outline() {
    final f = clamp01(motion.fullness.value);
    final belly = 4 + 5 * f - 3 * _tight;
    return Path()
      ..moveTo(-57, -200)
      ..cubicTo(-64 - belly, -160, -68 - belly, -110, -68 - belly * .7, -66)
      ..quadraticBezierTo(-70, -22, -46, -22)
      ..lineTo(46, -22)
      ..quadraticBezierTo(70, -22, 68 + belly * .7, -66)
      ..cubicTo(68 + belly, -110, 64 + belly, -160, 57, -200)
      ..close();
  }

  /// Straps are pulled in as the bag fills, and all the way when it is shut.
  double get _tight => clamp01(motion.fullness.value * .85 + motion.lid.value * .4);

  void _body(Canvas canvas, _Cloth c) {
    final outline = _outline();
    canvas
      ..drawOval(_mouth, Paint()..color = c.deep)
      ..drawOval(_mouth.deflate(3.5), Paint()..color = _inside)
      ..drawPath(outline, _lit(c));
  }

  /// Light from the left, as everywhere in the app.
  static Paint _lit(_Cloth c) => Paint()
    ..shader = LinearGradient(
      colors: [c.light, c.base, c.base, c.dark],
      stops: const [0, .2, .62, 1],
    ).createShader(const Rect.fromLTRB(-78, -200, 78, -22));

  /// What lies in front of the contents: the collar, and the rim of the window.
  void _front(Canvas canvas, _Cloth c) {
    final collar = Path()
      ..moveTo(-57, -201)
      ..quadraticBezierTo(0, -182, 57, -201)
      ..lineTo(59, -181)
      ..lineTo(-59, -181)
      ..close();
    canvas
      ..drawPath(collar, _lit(c))
      ..drawPath(
        Path()
          ..moveTo(-57, -200.5)
          ..quadraticBezierTo(0, -181.5, 57, -200.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = c.light,
      )
      ..drawRRect(
        _window,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = c.dark,
      )
      ..drawPath(
        _stitches,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..color = c.light,
      );
  }

  void _pocket(Canvas canvas, _Cloth c) {
    final pocket = Path()
      ..moveTo(-99, -82)
      ..quadraticBezierTo(-82, -76, -66, -82)
      ..lineTo(-62, -28)
      ..lineTo(-88, -25)
      ..quadraticBezierTo(-97, -25, -98, -36)
      ..close();
    canvas
      ..drawPath(pocket, Paint()..color = c.dark)
      ..drawPath(
        Path()
          ..moveTo(-99, -82)
          ..quadraticBezierTo(-82, -76, -66, -82),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..color = c.light,
      );
    final mesh = Paint()
      ..strokeWidth = .9
      ..color = c.deep.withValues(alpha: .6);
    canvas
      ..save()
      ..clipPath(pocket);
    for (var i = 0; i < 9; i++) {
      final x = -104.0 + i * 7;
      canvas
        ..drawLine(Offset(x, -76), Offset(x + 30, -22), mesh)
        ..drawLine(Offset(x + 30, -76), Offset(x, -22), mesh);
    }
    canvas.restore();
  }

  // ---------------------------------------------------------------- contents

  void _contents(Canvas canvas) {
    canvas.drawRRect(_window, Paint()..color = _inside);
    final rib = Paint()..color = const Color(0xFF1E2E39);
    for (final x in const [-38.0, -6.0, 26.0]) {
      canvas.drawRRect(RRect.fromLTRBR(x, -176, x + 12, -42, const Radius.circular(6)), rib);
    }
    final inside = [
      for (final thing in motion.things.values)
        if (thing.look.place == GearPlace.inside) thing,
    ]..sort((a, b) => a.look.depth.compareTo(b.look.depth));
    canvas
      ..save()
      ..clipPath(_opening);
    for (final thing in inside) {
      if (!thing.falling && !thing.leaving) _thing(canvas, thing);
    }
    for (final thing in inside) {
      if (thing.falling || thing.leaving) _thing(canvas, thing);
    }
    canvas.restore();
  }

  /// Where things can be seen: in the window, and above the mouth.
  static final _opening = Path()
    ..addRRect(_window)
    ..addRect(const Rect.fromLTRB(-150, -600, 150, -200))
    ..addOval(_mouth);

  void _place(Canvas canvas, GearPlace place) {
    for (final thing in motion.things.values) {
      if (thing.look.place == place) _thing(canvas, thing);
    }
  }

  void _thing(Canvas canvas, BagThing thing) {
    final q = thing.squash.value * .1;
    final w = thing.size.width * (1 + q), h = thing.size.height * (1 - q);
    final bottom = thing.at.dy + thing.size.height / 2;
    final r = Rect.fromLTWH(thing.at.dx - w / 2, bottom - h, w, h);
    if (thing.shown >= 1) return paintGear(canvas, thing.look, r);
    canvas.saveLayer(
      r.inflate(6),
      Paint()..color = Colors.black.withValues(alpha: clamp01(thing.shown)),
    );
    paintGear(canvas, thing.look, r);
    canvas.restore();
  }

  // ------------------------------------------------------------------ straps

  void _shadow(Canvas canvas) {
    final shade = Paint()..color = const Color(0xFF071219).withValues(alpha: night ? .42 : .15);
    canvas.drawOval(const Rect.fromLTRB(-92, -9, 100, 9), shade);
    if (motion.things.values.any((t) => t.look.place == GearPlace.ground && !t.leaving)) {
      canvas.drawOval(const Rect.fromLTRB(-156, -5, -86, 6), shade);
    }
  }

  void _straps(Canvas canvas) {
    final pad = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9
      ..color = _web;
    for (final side in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(side * 38, -194)
          ..cubicTo(side * 74, -196, side * 86, -150, side * 81, -106)
          ..quadraticBezierTo(side * 78, -76, side * 60, -56),
        pad,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(-13, -204)
        ..cubicTo(-15, -230, 15, -230, 13, -204),
      pad..strokeWidth = 5,
    );
  }

  /// Two straps across the front. They hang while the bag is empty and are
  /// drawn tight as it fills.
  void _webbing(Canvas canvas) {
    final tight = _tight;
    final seams = _outline();
    final strap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..color = _web;
    for (final (y, reach, buckle) in const [(-119.0, 71.0, -34.0), (-67.0, 72.0, 34.0)]) {
      final hang = (1 - tight) * 15;
      canvas
        ..save()
        ..clipPath(seams)
        ..drawPath(
          Path()
            ..moveTo(-reach - 8, y - 1)
            ..quadraticBezierTo(0, y + hang * 2, reach + 8, y - 1),
          strap,
        )
        ..restore();
      // The buckle, and the end that gets longer the more you pull.
      final at = Offset(buckle, y + hang * .8);
      canvas
        ..drawPath(
          Path()
            ..moveTo(at.dx + 4, at.dy)
            ..quadraticBezierTo(at.dx + 12, at.dy + 2, at.dx + 10, at.dy + 8 + tight * 11),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = _web,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: at, width: 13, height: 9.4),
            const Radius.circular(2.6),
          ),
          Paint()..color = const Color(0xFF0E1920),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: at, width: 6.6, height: 2.6),
            const Radius.circular(1.3),
          ),
          Paint()..color = const Color(0xFF8FA1AC),
        );
    }
  }

  // --------------------------------------------------------------------- lid

  /// A flap hinged along the back of the mouth, [turn] radians over from
  /// standing up. Past a quarter turn we see its outside.
  void _lid(Canvas canvas, double turn) {
    final up = math.cos(turn), near = math.sin(turn);
    final shut = up < 0;
    final reach = (shut ? 46 : 42) * up;
    final wide = 62 + near.abs() * 7 + (shut ? 4 : 0);
    const hinge = -203.0;
    // Shut, it lies over a full bag and so stands a little proud of it.
    final crown = shut ? 11 * up.abs() : 0.0;
    final edge = hinge - reach;
    final flap = Path()
      ..moveTo(-wide + 3, hinge)
      ..quadraticBezierTo(-wide * .9, hinge - crown, -wide * .5, hinge - crown)
      ..lineTo(wide * .5, hinge - crown)
      ..quadraticBezierTo(wide * .9, hinge - crown, wide - 3, hinge)
      ..lineTo(wide, lerp(hinge, edge, .6))
      ..quadraticBezierTo(wide, edge, wide * .72, edge)
      ..quadraticBezierTo(0, edge + (shut ? 7 : -5) * up.abs(), -wide * .72, edge)
      ..quadraticBezierTo(-wide, edge, -wide, lerp(hinge, edge, .6))
      ..close();
    _wearing(canvas, (canvas, c) {
      canvas.drawPath(
        flap,
        Paint()
          ..shader = LinearGradient(
            colors: shut
                ? [c.light, c.base, c.base, c.dark]
                : [c.dark, Color.lerp(c.dark, c.deep, .5)!, c.deep, c.deep],
            stops: const [0, .2, .62, 1],
          ).createShader(Rect.fromLTRB(-wide, -270, wide, -150)),
      );
      if (shut) {
        final y = lerp(hinge, edge, .42);
        canvas
          ..drawLine(
            Offset(-wide * .62, y),
            Offset(wide * .62, y),
            Paint()
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round
              ..color = c.deep,
          )
          ..drawLine(
            Offset(wide * .62, y),
            Offset(wide * .62 + 3, y + 7),
            Paint()
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round
              ..color = _web,
          );
      } else {
        // Its underside: a bound edge and a flat mesh pocket.
        canvas
          ..drawPath(
            flap,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = c.base,
          )
          ..drawLine(
            Offset(-wide * .74, lerp(hinge, edge, .62)),
            Offset(wide * .74, lerp(hinge, edge, .62)),
            Paint()
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round
              ..color = c.base.withValues(alpha: .75),
          );
      }
    });
    if (!shut) return;
    // Two straps hold it down. They click in last.
    final click = clamp01((motion.lid.value - .72) / .28);
    final strap = Paint()
      ..strokeWidth = 5
      ..color = _web;
    for (final x in const [-30.0, 30.0]) {
      final end = lerp(edge - 6, -147, click);
      canvas
        ..drawLine(Offset(x, edge - 12), Offset(x, end), strap)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, end), width: 11, height: 12.5),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xFF0E1920),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, end), width: 6, height: 2.8),
            const Radius.circular(1.4),
          ),
          Paint()..color = const Color(0xFF8FA1AC),
        );
    }
  }

  static Path _dashed(Path path) {
    final out = Path();
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        out.addPath(metric.extractPath(d, d + 4), Offset.zero);
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(RucksackPainter old) => old.motion != motion || old.night != night;
}
