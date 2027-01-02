import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show CustomPainter;

import '../../core/scenery/noise.dart' show clamp01, lerp;

/// How the lantern hangs at this moment. A pendulum on a wire: the phone's tilt
/// pulls at it, a finger pushes it, and the flame leans into its own wind.
class LampSwing extends ChangeNotifier {
  /// Radians from straight down.
  double angle = 0;
  double _speed = 0;

  /// Where the tilt would have it come to rest.
  double rest = 0;

  /// -1 to 1, what the flame feels: its own movement and a draught.
  double wind = 0;
  double _time = 0;

  static const _pull = 11.0, _drag = 1.1, _most = .36;

  /// The flame is never quite the same height twice.
  double get flicker =>
      1 +
      .035 * math.sin(_time * 7.3) +
      .03 * math.sin(_time * 11.9 + 1.7) +
      .025 * math.sin(_time * 2.1);

  void push(double speed) => _speed = (_speed + speed).clamp(-1.4, 1.4);

  /// Straight down, and no longer moving.
  void hang() {
    angle = _speed = rest = wind = 0;
    notifyListeners();
  }

  void step(double seconds) {
    final dt = math.min(seconds, .032);
    _time += dt;
    _speed += (-_pull * (angle - rest) - _drag * _speed) * dt;
    angle += _speed * dt;
    if (angle.abs() > _most) {
      angle = angle.clamp(-_most, _most);
      _speed *= -.3;
    }
    final draught = .16 * math.sin(_time * .9) * math.sin(_time * .37 + 1);
    wind += ((-_speed * .7 + draught).clamp(-1.0, 1.0) - wind) * math.min(1, dt * 7);
    notifyListeners();
  }
}

/// A hurricane lantern, the laltain of every village veranda, hanging in the
/// light it gives. The light is the point: at full flame the whole screen is
/// nearly white.
class LanternPainter extends CustomPainter {
  LanternPainter({required this.swing, required this.level}) : super(repaint: swing);

  final LampSwing swing;

  /// The flame, from a glimmer to as high as it goes.
  final double level;

  static const _dusk = [
    (at: 0.0, core: Color(0xFF6B3A12), edge: Color(0xFF080604)),
    (at: .35, core: Color(0xFFF2A640), edge: Color(0xFF3A1E0B)),
    (at: .7, core: Color(0xFFFFE9B8), edge: Color(0xFFE39A3C)),
    (at: 1.0, core: Color(0xFFFFFFFF), edge: Color(0xFFFFF1D2)),
  ];

  /// The colour at the edge of the screen for [level], which is what anything
  /// written there has to stand out from.
  static Color edgeAt(double level) => _between(level, (s) => s.edge);

  static Color _between(double level, Color Function(({double at, Color core, Color edge})) of) {
    for (var i = 1; i < _dusk.length; i++) {
      final a = _dusk[i - 1], b = _dusk[i];
      if (level <= b.at) return Color.lerp(of(a), of(b), (level - a.at) / (b.at - a.at))!;
    }
    return of(_dusk.last);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.height / 620, size.width / 330);
    final pivot = Offset(size.width / 2, -30 * u);
    final wire = math.min(230 * u, size.height * .34);
    final flame = pivot + Offset.fromDirection(math.pi / 2 - swing.angle, wire + 158 * u);

    final reach = size.longestSide * lerp(.42, .95, level) * lerp(1, swing.flicker, .35);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = Gradient.radial(
          flame,
          reach,
          [_between(level, (s) => s.core), edgeAt(level)],
          [lerp(.02, .12, level), 1],
        ),
    );

    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(-swing.angle)
      ..drawLine(
        Offset.zero,
        Offset(0, wire),
        Paint()
          ..color = const Color(0xFF2A2320)
          ..strokeWidth = 2.4 * u,
      )
      ..translate(0, wire)
      ..scale(u);
    _lantern(canvas);
    canvas.restore();
  }

  void _lantern(Canvas canvas) {
    final tin = Color.lerp(const Color(0xFF123A40), const Color(0xFF2B8A8C), level)!;
    final shade = Color.lerp(const Color(0xFF0A2226), const Color(0xFF1C6568), level)!;
    final bright = Color.lerp(const Color(0xFF2A6A6C), const Color(0xFF7CC9C2), level)!;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // The wire handle, over the hook.
    canvas.drawPath(
      Path()
        ..moveTo(-52, 74)
        ..cubicTo(-58, 20, -26, 0, 0, 0)
        ..cubicTo(26, 0, 58, 20, 52, 74),
      stroke
        ..color = const Color(0xFF2A2320)
        ..strokeWidth = 3,
    );
    // The two tubes that carry air down to the burner.
    for (final side in [-1.0, 1.0]) {
      final tube = Path()
        ..moveTo(side * 20, 56)
        ..cubicTo(side * 62, 52, side * 70, 84, side * 69, 130)
        ..cubicTo(side * 69, 190, side * 66, 214, side * 46, 226);
      canvas
        ..drawPath(
          tube,
          stroke
            ..color = shade
            ..strokeWidth = 10,
        )
        ..drawPath(
          tube.shift(Offset(-side * 2, 0)),
          stroke
            ..color = tin
            ..strokeWidth = 6,
        );
    }
    _glass(canvas);

    final fill = Paint()..color = tin;
    final dark = Paint()..color = shade;
    // Chimney, crown and collar.
    canvas
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          -16,
          30,
          16,
          58,
          topLeft: const Radius.circular(9),
          topRight: const Radius.circular(9),
        ),
        fill,
      )
      ..drawRRect(RRect.fromLTRBR(-34, 54, 34, 66, const Radius.circular(6)), dark)
      ..drawPath(
        Path()
          ..moveTo(-27, 82)
          ..quadraticBezierTo(-25, 64, 0, 64)
          ..quadraticBezierTo(25, 64, 27, 82)
          ..close(),
        fill,
      );
    for (var i = -1; i <= 1; i++) {
      canvas.drawCircle(Offset(i * 9.0, 43), 2.4, dark);
    }
    // Burner, tank, and the little wheel that turns the wick.
    canvas
      ..drawRRect(RRect.fromLTRBR(-25, 188, 25, 203, const Radius.circular(5)), dark)
      ..drawPath(
        Path()
          ..moveTo(-38, 202)
          ..lineTo(38, 202)
          ..cubicTo(60, 206, 66, 222, 67, 240)
          ..quadraticBezierTo(67, 250, 57, 250)
          ..lineTo(-57, 250)
          ..quadraticBezierTo(-67, 250, -67, 240)
          ..cubicTo(-66, 222, -60, 206, -38, 202)
          ..close(),
        fill,
      )
      ..drawRRect(RRect.fromLTRBR(-71, 244, 71, 254, const Radius.circular(5)), dark)
      ..drawLine(
        const Offset(-44, 214),
        const Offset(-18, 210),
        stroke
          ..color = bright
          ..strokeWidth = 3.4,
      );
    final wheel = Offset(38, 195);
    canvas
      ..drawLine(
        const Offset(22, 195),
        wheel,
        stroke
          ..color = const Color(0xFF3A2C20)
          ..strokeWidth = 3,
      )
      ..drawCircle(wheel, 7, Paint()..color = const Color(0xFFB98A3E));
    for (var i = 0; i < 4; i++) {
      final a = level * 9 + i * math.pi / 4;
      canvas.drawLine(
        wheel - Offset.fromDirection(a, 6),
        wheel + Offset.fromDirection(a, 6),
        stroke
          ..color = const Color(0xFF6E4D1C)
          ..strokeWidth = 1.2,
      );
    }
  }

  void _glass(Canvas canvas) {
    final globe = Path()
      ..moveTo(-24, 82)
      ..cubicTo(-30, 104, -48, 118, -48, 146)
      ..cubicTo(-48, 170, -28, 176, -25, 189)
      ..lineTo(25, 189)
      ..cubicTo(28, 176, 48, 170, 48, 146)
      ..cubicTo(48, 118, 30, 104, 24, 82)
      ..close();
    canvas
      ..drawPath(
        globe,
        Paint()
          ..shader = Gradient.radial(const Offset(0, 158), 84, [
            Color.lerp(const Color(0xFFD97A22), const Color(0xFFFFF6DC), level)!,
            Color.lerp(const Color(0x66471F0A), const Color(0xCCFFDC8E), level)!,
          ]),
      )
      ..save()
      ..clipPath(globe);
    _flame(canvas);
    canvas
      ..restore()
      ..drawPath(
        globe,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0x59FFFFFF),
      )
      // One long reflection, or it would not look like glass.
      ..drawPath(
        Path()
          ..moveTo(-28, 112)
          ..cubicTo(-38, 126, -40, 138, -37, 154),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4
          ..color = const Color(0x8CFFFFFF),
      );
    // The guard wires.
    final guard = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = const Color(0xFF2A2320);
    canvas
      ..drawLine(const Offset(-69, 128), const Offset(69, 128), guard)
      ..drawArc(const Rect.fromLTRB(-50, 156, 50, 176), 0, math.pi, false, guard);
  }

  void _flame(Canvas canvas) {
    const foot = Offset(0, 186);
    final high = lerp(15, 84, level) * swing.flicker;
    final wide = lerp(9, 19, level);
    final lean = swing.wind * high * .55;
    for (final (share, color) in [
      (1.0, Color.lerp(const Color(0xFFE8641B), const Color(0xFFFFA62B), level)!),
      (.74, const Color(0xFFFFD257)),
      (.46, const Color(0xFFFFFBEA)),
    ]) {
      final h = high * share, w = wide * lerp(.55, 1, share), tip = lean * share;
      canvas.drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy)
          ..cubicTo(
            -w * 1.15,
            foot.dy - h * .12,
            -w * .9 + tip * .35,
            foot.dy - h * .5,
            tip,
            foot.dy - h,
          )
          ..cubicTo(
            w * .9 + tip * .35,
            foot.dy - h * .5,
            w * 1.15,
            foot.dy - h * .12,
            foot.dx,
            foot.dy,
          ),
        Paint()..color = color,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: foot.translate(0, -3), width: wide * .9, height: 9),
      Paint()..color = const Color(0x8C3F7FD0),
    );
  }

  @override
  bool shouldRepaint(LanternPainter old) => old.level != level || old.swing != swing;
}

/// Everything in red, and only red. The eye keeps its night sight in red light,
/// so nothing on the page may shine in another colour, not even a button.
const onlyRed = ColorFilter.matrix([
  .34, .50, .16, 0, 0, //
  0, 0, 0, 0, 0, //
  0, 0, 0, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// How much light a level asks of the screen itself.
double screenLevel(double level) => clamp01(lerp(.02, 1, level));
