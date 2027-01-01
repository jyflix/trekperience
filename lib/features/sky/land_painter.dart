import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import '../../core/theme/type.dart';
import '../../domain/sky/turn.dart';
import 'sky_light.dart';
import 'sky_motion.dart';
import 'sky_view.dart';
import 'skyline.dart';

/// The hills around the camp, the tents, and the names of the directions along
/// the ground.
class LandPainter extends CustomPainter {
  LandPainter({
    required this.motion,
    required this.skyline,
    required this.tentsAt,
    required this.scaler,
  }) : super(repaint: motion);

  final SkyMotion motion;
  final Skyline skyline;

  /// The bearing of the tents. Null where nobody sleeps in one.
  final double? tentsAt;
  final TextScaler scaler;

  /// How far to either side hills are drawn: further than any screen shows.
  static const _reach = 125 * math.pi / 180;

  late final _names = [
    for (final (i, name) in const [
      'North',
      'NE',
      'East',
      'SE',
      'South',
      'SW',
      'West',
      'NW',
    ].indexed)
      TextPainter(
        text: TextSpan(
          text: name,
          style: (i.isEven ? Type.smallStrong : Type.caption).copyWith(
            color: Colors.white.withValues(alpha: i.isEven ? .86 : .56),
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final view = motion.view(size);
    final light = SkyLight.of(motion.sky);
    final foot = light.at(motion.azimuth, 0);
    const ink = Color(0xFF02050B);
    canvas.clipRect(Offset.zero & size);

    // Looking down past the ground, there is nothing but ground.
    if (view.ahead.altitude < -.5) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Color.lerp(foot, ink, .86)!);
    }
    final far = Color.lerp(foot, ink, lerp(.42, .5, light.deep))!;
    _hill(canvas, view, skyline.far, far);
    if (skyline.snow case final snow?) {
      final moon = motion.sky.moonDrowns;
      _band(
        canvas,
        view,
        skyline.far,
        snow,
        Color.lerp(far, const Color(0xFFC6D5F2), .13 + .3 * moon + .16 * light.glow)!,
      );
    }
    _hill(canvas, view, skyline.middle, Color.lerp(foot, ink, lerp(.62, .68, light.deep))!);
    _hill(canvas, view, skyline.near, Color.lerp(foot, ink, .86)!, feet: ink);
    if (tentsAt case final at?) _tents(canvas, view, at, light);
    _directions(canvas, view);

    // Keep the stars out of the words at the top.
    const brow = Rect.fromLTRB(0, 0, 2000, 150);
    canvas.drawRect(
      brow,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(0, 150),
          [
            light.top.withValues(alpha: .8),
            light.top.withValues(alpha: .6),
            light.top.withValues(alpha: 0),
          ],
          const [0, .55, 1],
        ),
    );
  }

  Iterable<(double, int)> _steps() sync* {
    const one = 2 * math.pi / Skyline.steps;
    final from = ((motion.azimuth - _reach) / one).floor();
    final to = ((motion.azimuth + _reach) / one).ceil();
    for (var i = from; i <= to; i++) {
      yield (i * one, i % Skyline.steps);
    }
  }

  void _hill(Canvas canvas, SkyView view, Float32List ring, Color colour, {Color? feet}) {
    // The lower edge has to lie outside the screen, yet never right behind the
    // eye, where the projection runs away.
    final under = view.ahead.altitude > .7 ? -1.0 : -1.5;
    final points = [for (final (a, i) in _steps()) view.throwTo(wayTowards(a, ring[i]))];
    final low = [
      for (var a = motion.azimuth + _reach; a > motion.azimuth - _reach; a -= .2)
        view.throwTo(wayTowards(a, under)),
    ];
    final paint = Paint()..color = colour;
    if (feet != null) {
      final a = view.throwTo(wayTowards(motion.azimuth, 0));
      final b = view.throwTo(wayTowards(motion.azimuth, -.6));
      paint.shader = ui.Gradient.linear(a, b, [colour, Color.lerp(colour, feet, .6)!]);
    }
    canvas.drawPath(Path()..addPolygon([...points, ...low], true), paint);
  }

  void _band(Canvas canvas, SkyView view, Float32List top, Float32List bottom, Color colour) {
    final upper = <Offset>[], lower = <Offset>[];
    for (final (a, i) in _steps()) {
      upper.add(view.throwTo(wayTowards(a, top[i])));
      lower.add(view.throwTo(wayTowards(a, bottom[i])));
    }
    canvas.drawPath(
      Path()..addPolygon([...upper, ...lower.reversed], true),
      Paint()..color = colour,
    );
  }

  /// Two tents with a lamp inside. They say how dark it is out here.
  void _tents(Canvas canvas, SkyView view, double at, SkyLight light) {
    for (final (aside, size) in const [(.0, 1.0), (.085, .74)]) {
      final a = at + aside;
      final ground = Skyline.heightOf(skyline.near, a).clamp(radians(-3.4), radians(-.6)) - .012;
      Offset spot(double x, double y) =>
          view.throwTo(wayTowards(a + radians(x * size), ground + radians(y * size)));
      final top = spot(0, 2.9), left = spot(-2.9, 0), right = spot(2.9, 0);
      if (!view.shows(top, 80)) continue;
      final wide = (right - left).distance;
      final middle = Offset.lerp(left, right, .5)!;
      canvas.drawCircle(
        middle,
        wide * 1.5,
        Paint()
          ..shader = ui.Gradient.radial(middle, wide * 1.5, [
            const Color(0xFFFFA64D).withValues(alpha: .26 * light.deep),
            const Color(0x00FFA64D),
          ]),
      );
      final tent = Path()
        ..moveTo(left.dx, left.dy)
        ..quadraticBezierTo(spot(-1.5, 1.9).dx, spot(-1.5, 1.9).dy, top.dx, top.dy)
        ..quadraticBezierTo(spot(1.5, 1.9).dx, spot(1.5, 1.9).dy, right.dx, right.dy)
        ..close();
      canvas
        ..drawPath(
          tent,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.lerp(middle, top, .25)!,
              wide * .62,
              const [Color(0xFFFFD58A), Color(0xFFE9813A), Color(0xFF8E3B1E)],
              const [0, .5, 1],
            ),
        )
        ..drawPath(
          Path()..addPolygon([spot(-.55, 0), spot(0, 2.1), spot(.55, 0)], true),
          Paint()..color = const Color(0x66551D0C),
        );
    }
  }

  void _directions(Canvas canvas, SkyView view) {
    for (final (i, name) in _names.indexed) {
      final a = i * math.pi / 4;
      if (view.ahead.dot(wayTowards(a, 0)) < 0) continue;
      const height = -5.2 * math.pi / 180;
      final p = view.throwTo(wayTowards(a, height));
      if (!view.shows(p, 30)) continue;
      final edge = smoothstep(-4, 30, math.min(p.dx, view.size.width - p.dx));
      final beside = view.throwTo(wayTowards(a + .03, height));
      canvas
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate((beside - p).direction);
      final at = Offset(-name.width / 2, -name.height / 2);
      if (edge < 1) {
        canvas.saveLayer(at & name.size, Paint()..color = Colors.white.withValues(alpha: edge));
        name.paint(canvas, at);
        canvas.restore();
      } else {
        name.paint(canvas, at);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(LandPainter old) =>
      old.motion != motion ||
      old.skyline != skyline ||
      old.tentsAt != tentsAt ||
      old.scaler != scaler;
}
