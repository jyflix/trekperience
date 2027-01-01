import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import 'compass_maths.dart';
import 'panorama.dart';

/// Where the sun crosses the horizon today.
typedef SunMarks = ({double rise, String riseAt, double set, String setAt});

/// The whole way round as you see it: mountains on the horizon that slide past
/// as you turn, and at your feet the ring of a compass lying on the ground. What
/// is straight ahead is at the far edge of the ring, under its place on the
/// horizon.
class HorizonPainter extends CustomPainter {
  HorizonPainter({
    required this.heading,
    required this.land,
    required this.light,
    required this.c,
    required this.sun,
    required this.bearing,
    required this.isOn,
    required this.isStill,
    required this.horizon,
  }) : super(repaint: heading);

  /// Runs on past 360. Null inside means the compass has not answered yet.
  final ValueNotifier<double?> heading;
  final Panorama land;
  final Light light;
  final Palette c;
  final SunMarks? sun;
  final double? bearing;

  /// They point along [bearing].
  final bool isOn;

  /// No compass: the ring lies still with north at its far side, and nothing
  /// pretends to know what is straight ahead.
  final bool isStill;

  /// How far down the horizon lies, in pixels.
  final double horizon;

  /// Degrees across the screen, about what an eye takes in at a glance.
  static const fov = 100.0;

  static const _flagRed = Color(0xFFD92F45), _sun = Color(0xFFFFC426);

  @override
  void paint(Canvas canvas, Size size) {
    final at = heading.value ?? 0;
    final known = heading.value != null || isStill;
    _sky(canvas, size);
    _land(canvas, size, at);
    if (known && !isStill) _places(canvas, size, at);
    _ring(canvas, size, at, known);
    if (!isStill) _pointer(canvas, size);
  }

  void _sky(Canvas canvas, Size size) {
    final sky = Rect.fromLTWH(0, 0, size.width, horizon + 30);
    canvas
      ..drawRect(
        sky,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [light.skyTop, light.skyMid, light.skyLow],
            stops: const [0, .55, 1],
          ).createShader(sky),
      )
      ..drawRect(
        Rect.fromLTRB(0, horizon + 18, size.width, size.height),
        Paint()..color = c.ground,
      );
  }

  double _x(double azimuth, double at, Size size) =>
      size.width / 2 + turnTo(at, azimuth) / fov * size.width;

  void _land(Canvas canvas, Size size, double at) {
    final round = size.width * 360 / fov;
    final left = -wrap(at) / 360 * round + size.width / 2;
    for (final shift in [left - round, left, left + round]) {
      if (shift > size.width || shift + round < 0) continue;
      canvas
        ..save()
        ..translate(shift, horizon);
      canvas
        ..drawPicture(land.picture(light, c.ground))
        ..restore();
    }
  }

  /// Names of the directions over the mountains, the sun where it comes and
  /// goes, and the flag that marks the chosen way.
  void _places(Canvas canvas, Size size, double at) {
    final white = light.wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    for (final place in Bearing.values) {
      final x = _x(place.degrees, at, size);
      if (x < -90 || x > size.width + 90) continue;
      // Full in the middle, gone at the edges.
      final near = clamp01(1.25 - (x - size.width / 2).abs() / (size.width * .5));
      if (near <= 0) continue;
      final color = ink.withValues(alpha: near * (place.isMain ? 1 : .72));
      final y = horizon - land.height - (place.isMain ? 47 : 38);
      _text(
        canvas,
        place.isMain ? place.label : place.short,
        Offset(x, y),
        (place.isMain ? Type.title : Type.label).tint(color),
      );
      if (place.isMain) {
        _text(canvas, place.hindi, Offset(x, y + 21), Type.hindi(14, weight: 620).tint(color));
      }
      canvas.drawLine(
        Offset(x, y + (place.isMain ? 33 : 13)),
        Offset(x, y + (place.isMain ? 41 : 20)),
        Paint()
          ..color = color
          ..strokeWidth = 2,
      );
    }
    if (sun case final sun?) {
      for (final (azimuth, words) in [
        (sun.rise, 'Sunrise ${sun.riseAt}'),
        (sun.set, 'Sunset ${sun.setAt}'),
      ]) {
        final x = _x(azimuth, at, size);
        if (x < -60 || x > size.width + 60) continue;
        final low = horizon + 18;
        canvas
          ..save()
          ..clipRect(Rect.fromLTRB(0, 0, size.width, low))
          ..drawCircle(Offset(x, low), 22, Paint()..color = _sun.withValues(alpha: .3))
          ..drawCircle(Offset(x, low), 14, Paint()..color = _sun)
          ..restore();
        _text(
          canvas,
          words,
          // Held on the page for as long as the sun is.
          Offset(x.clamp(66, size.width - 66), low + 14),
          Type.smallStrong.tint(c.ink),
        );
      }
    }
    if (bearing case final bearing?) {
      final x = _x(bearing, at, size);
      if (x > -20 && x < size.width + 20) {
        final foot = Offset(x, horizon + 18);
        canvas
          ..drawLine(
            foot,
            foot.translate(0, -58),
            Paint()
              ..color = ink
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round,
          )
          ..drawPath(
            Path()
              ..moveTo(x + 1, foot.dy - 58)
              ..lineTo(x + 28, foot.dy - 48)
              ..lineTo(x + 1, foot.dy - 37)
              ..close(),
            Paint()..color = isOn ? _sun : _flagRed,
          );
      }
    }
  }

  /// The compass on the ground, seen from where you stand.
  void _ring(Canvas canvas, Size size, double at, bool known) {
    final top = horizon + 76;
    final room = size.height - top - 24;
    final rx = math.min(size.width * .42, room * .95);
    final ry = math.min(rx * .56, room / 2);
    final middle = Offset(size.width / 2, top + ry);
    Offset on(double azimuth, [double out = 1]) {
      final a = (azimuth - at) * math.pi / 180;
      return middle + Offset(math.sin(a) * rx * out, -math.cos(a) * ry * out);
    }

    final plate = Rect.fromCenter(center: middle, width: rx * 2, height: ry * 2);
    canvas
      ..drawOval(plate.inflate(15).translate(0, 7), Paint()..color = c.line)
      ..drawOval(plate.inflate(15), Paint()..color = c.surface);
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 72; i++) {
      final long = i % 18 == 0 ? .0 : (i % 9 == 0 ? .9 : (i % 2 == 0 ? .945 : .965));
      if (long == 0) continue;
      canvas.drawLine(
        on(i * 5, long),
        on(i * 5, 1),
        tick
          ..color = i % 9 == 0 ? c.ink : c.inkFaint
          ..strokeWidth = i % 9 == 0 ? 2.4 : 1.4,
      );
    }
    if (!known) return;
    for (final place in Bearing.values.where((place) => place.isMain)) {
      final spot = on(place.degrees, .93);
      // Nearer letters are larger, as they would be on the ground.
      final near = lerp(.82, 1.16, (spot.dy - middle.dy + ry) / (ry * 2));
      _text(
        canvas,
        place.short,
        spot,
        Type.title.copyWith(fontSize: 21 * near).tint(place == Bearing.north ? c.danger : c.ink),
      );
    }
    if (sun case final sun?) {
      for (final (azimuth, up) in [(sun.rise, -1.0), (sun.set, 1.0)]) {
        final spot = on(azimuth, .78);
        final arrow = Path()
          ..moveTo(spot.dx, spot.dy - 4.6 * up)
          ..lineTo(spot.dx, spot.dy + 4.6 * up)
          ..moveTo(spot.dx - 3.6, spot.dy + 1.2 * up)
          ..lineTo(spot.dx, spot.dy + 4.6 * up)
          ..lineTo(spot.dx + 3.6, spot.dy + 1.2 * up);
        canvas
          ..drawCircle(spot, 10, Paint()..color = _sun)
          ..drawPath(
            arrow,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = 2
              ..color = const Color(0xFF1C1500),
          );
      }
    }
    // The needle.
    final tip = on(0, .68), tail = on(180, .68);
    final side = Offset(tip.dy - tail.dy, tail.dx - tip.dx);
    final wide = side / math.max(1, side.distance) * 8;
    canvas
      ..drawPath(
        Path()..addPolygon([tip, middle + wide, middle - wide], true),
        Paint()..color = c.danger,
      )
      ..drawPath(
        Path()..addPolygon([tail, middle + wide, middle - wide], true),
        Paint()..color = c.inkFaint,
      )
      ..drawCircle(middle, 4.5, Paint()..color = c.surface);
    if (bearing case final bearing?) {
      // The way to go, and the turn that is still missing.
      canvas
        ..drawLine(
          middle,
          on(bearing, .84),
          Paint()
            ..color = c.ink
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        )
        ..drawCircle(on(bearing, .84), 7.5, Paint()..color = c.ink)
        ..drawCircle(on(bearing, .84), 4.5, Paint()..color = isOn ? _sun : _flagRed);
    }
  }

  /// Straight ahead.
  void _pointer(Canvas canvas, Size size) {
    final x = size.width / 2;
    final y = horizon + 53;
    canvas.drawPath(
      Path()
        ..moveTo(x, y - 8)
        ..lineTo(x - 8, y + 5)
        ..lineTo(x + 8, y + 5)
        ..close(),
      Paint()..color = c.ink,
    );
  }

  static final _written = <(String, TextStyle), TextPainter>{};

  /// Laid out once for every word and colour. They come back sixty times a
  /// second.
  static void _text(Canvas canvas, String words, Offset centre, TextStyle style) {
    if (_written.length > 400) _written.clear();
    final painter = _written[(words, style)] ??= TextPainter(
      text: TextSpan(text: words, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, centre - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(HorizonPainter old) =>
      old.land != land ||
      old.light != light ||
      old.c != c ||
      old.sun != sun ||
      old.bearing != bearing ||
      old.isOn != isOn ||
      old.isStill != isStill ||
      old.horizon != horizon;
}
