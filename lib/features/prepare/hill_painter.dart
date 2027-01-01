import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../data/climb_plan.dart';
import 'hill_motion.dart';
import 'hill_shape.dart';

/// The hillside with its steps, a stone for every week and the walker.
class HillPainter extends CustomPainter {
  HillPainter(
    this.motion, {
    required this.plan,
    required this.scene,
    required this.light,
    required this.sun,
    required this.open,
  }) : super(repaint: motion);

  final HillMotion motion;
  final ClimbPlan plan;
  final SceneSpec scene;
  final Light light;
  final Color sun;

  /// The week whose sessions are listed below.
  final int open;

  static const _stone = Size(25, 33);

  static final _grass = () {
    final n = Noise(41);
    final blades = Path();
    for (var x = -300.0; x < HillShape.width + 300; x += n.range(7, 26)) {
      final y = _ground(x);
      for (var i = 0; i < 3; i++) {
        final tall = n.range(3, 7.5), lean = n.range(-3, 3);
        final foot = x + i * 1.9;
        blades
          ..moveTo(foot - .9, y + 1)
          ..quadraticBezierTo(foot, y - tall * .5, foot + lean, y - tall)
          ..quadraticBezierTo(foot + .9, y - tall * .4, foot + 1.1, y + 1);
      }
    }
    return blades;
  }();

  static final _rocks = () {
    final n = Noise(12);
    return [
      for (var x = -200.0; x < HillShape.width + 300; x += 34)
        Rect.fromCenter(
          center: Offset(x + n.range(-12, 12), _ground(x) + n.range(26, 190)),
          width: n.range(8, 30),
          height: n.range(4, 11),
        ),
    ];
  }();

  /// The real edge, step for step.
  static double _ground(double x) {
    if (x <= HillShape.start) return 0;
    if (x >= HillShape.summitX) return HillShape.summitY;
    final week = ClimbPlan.weeks[HillShape.weekAt(x) - 1];
    final into = x - HillShape.terraceX(week.number) - HillShape.terrace;
    final y = HillShape.terraceY(week.number);
    return into < 0 ? y : y - (into ~/ HillShape.tread + 1) * HillShape.riser;
  }

  static final _numbers = [
    for (var i = 1; i <= ClimbPlan.weeks.length; i++)
      TextPainter(
        text: TextSpan(
          text: '$i',
          style: Type.figure(15, weight: 720).copyWith(color: StonePaint.ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // The narrower the strip, the lower the walker stands in it.
    final low = size.height > 220 ? .75 : .80;
    final scale = (size.width / 390).clamp(.92, 1.5);
    canvas
      ..save()
      ..translate(size.width / 2, size.height * low)
      ..scale(scale)
      ..translate(-motion.eye.value, -HillShape.groundY(motion.eye.value));
    final seen = Rect.fromCenter(
      center: Offset(motion.eye.value, HillShape.groundY(motion.eye.value)),
      width: size.width / scale + 80,
      height: size.height * 2.4,
    );
    _hill(canvas, seen);
    for (final week in ClimbPlan.weeks) {
      if (seen.contains(HillShape.stone(week.number))) _milestone(canvas, week);
    }
    if (seen.right > HillShape.summitX) _summit(canvas);
    _walker(canvas);
    canvas.restore();
  }

  void _hill(Canvas canvas, Rect seen) {
    final ground = Matter.ground(scene.ground);
    final snowy = scene.ground == Ground.snow || scene.ground == Ground.ice;
    final soil = snowy
        ? const Color(0xFFD3E0EC)
        : Color.lerp(ground, const Color(0xFF6B4F38), .55)!;
    final body = Path.from(HillShape.edge)
      ..lineTo(HillShape.width + 400, 900)
      ..lineTo(-400, 900)
      ..close();
    canvas
      ..save()
      ..clipRect(seen)
      ..drawPath(body, Paint()..color = light.flat(soil));
    final rock = Paint()..color = light.shaded(soil).withValues(alpha: .5);
    for (final r in _rocks) {
      if (!seen.overlaps(r)) continue;
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), rock);
    }
    canvas
      ..save()
      ..clipPath(body)
      // What grows or lies on top follows every step.
      ..drawPath(
        HillShape.edge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..color = light.lit(ground),
      )
      ..restore();
    if (!snowy) canvas.drawPath(_grass, Paint()..color = light.lit(ground));

    // Painted steps are sessions done. Those of the open week are marked out.
    final todo = snowy ? const Color(0xFF8CA2B3) : Colors.white.withValues(alpha: .9);
    for (final week in ClimbPlan.weeks) {
      final from = HillShape.terraceX(week.number) + HillShape.terrace;
      if (from > seen.right) break;
      for (final (i, session) in week.sessions.indexed) {
        final done = plan.isDone(session);
        if (!done && week.number != open) continue;
        final x = from + i * HillShape.tread;
        final y = HillShape.terraceY(week.number) - (i + 1) * HillShape.riser;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 1, y - 1.5, HillShape.tread - 1, 4.5),
            const Radius.circular(2.2),
          ),
          Paint()..color = done ? sun : todo,
        );
      }
    }
    canvas.restore();
  }

  void _milestone(Canvas canvas, ClimbWeek week) {
    final foot = HillShape.stone(week.number);
    final done = plan.isFinished(week);
    final now = plan.now == week && !plan.isComplete;
    final r = Rect.fromLTWH(
      foot.dx - _stone.width / 2,
      foot.dy - _stone.height + 2,
      _stone.width,
      _stone.height,
    );
    if (now) {
      final at = r.topRight.translate(-2, 5);
      canvas
        ..drawCircle(
          at,
          26,
          Paint()
            ..shader = RadialGradient(colors: [sun.withValues(alpha: .6), sun.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: at, radius: 26)),
        )
        ..drawCircle(at, 10.5, Paint()..color = sun);
    }
    final shape = const StoneBorder(foot: 2).getOuterPath(r);
    final face = done || plan.fits(week) ? StonePaint.white : const Color(0xFFA9B5BA);
    canvas
      ..drawPath(
        shape.shift(const Offset(1.6, -.3)),
        Paint()..color = light.shaded(const Color(0xFF66747C)),
      )
      ..drawPath(shape, Paint()..color = Color.lerp(light.lit(face), face, .45)!);
    if (done) {
      canvas
        ..save()
        ..clipPath(shape)
        ..drawRect(Rect.fromLTWH(r.left, r.top, r.width, r.height * .38), Paint()..color = sun)
        ..restore();
    }
    final number = _numbers[week.number - 1];
    number.paint(
      canvas,
      Offset(r.center.dx - number.width / 2, r.bottom - (done ? 9.5 : 12) - number.height / 2),
    );
  }

  /// Level ground, a tent and a string of flags: what all the steps are for.
  void _summit(Canvas canvas) {
    final a = Offset(HillShape.summitX + 14, HillShape.summitY);
    final b = a.translate(118, 0);
    final pole = Paint()
      ..color = light.shaded(Matter.wood)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(a, a.translate(0, -66), pole)
      ..drawLine(b, b.translate(0, -54), pole);
    Landmarks.tent(canvas, light, a.translate(74, 1), 46, const Color(0xFFF07F37), 0);
    Landmarks.prayerFlags(
      canvas,
      light,
      a.translate(0, -65),
      b.translate(0, -53),
      flag: 10,
      time: motion.walked * 2 + motion.eye.value * .01,
    );
  }

  void _walker(Canvas canvas) {
    final at = motion.walker;
    canvas.drawOval(
      Rect.fromCenter(center: at.translate(0, 1), width: 26 - motion.hop * 9, height: 5),
      Paint()..color = const Color(0xFF071219).withValues(alpha: .2),
    );
    Landmarks.trekker(
      canvas,
      light,
      at.translate(0, 1 - motion.hop * 8),
      47,
      motion.walked * math.pi,
    );
  }

  @override
  bool shouldRepaint(HillPainter old) =>
      old.plan != plan || old.open != open || old.scene != scene || old.light.hour != light.hour;
}
