import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/theme/palette.dart';
import '../data/weather/weather.dart';

/// The weather as a small moving picture: rays turn, clouds drift, rain falls.
class WeatherGlyph extends StatefulWidget {
  const WeatherGlyph(this.kind, {this.size = 40, this.night = false, this.alive = true, super.key});

  final WeatherKind kind;
  final double size;
  final bool night;

  /// Turn off in lists of many.
  final bool alive;

  @override
  State<WeatherGlyph> createState() => _WeatherGlyphState();
}

class _WeatherGlyphState extends State<WeatherGlyph> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
    value: .12,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(WeatherGlyph old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    final on = widget.alive && !Motion.reduced(context);
    if (on == _c.isAnimating) return;
    on ? _c.repeat() : _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.kind.label,
    image: true,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _GlyphPainter(widget.kind, widget.night, _c, context.palette),
      ),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.kind, this.night, this.clock, this.c) : super(repaint: clock);

  final WeatherKind kind;
  final bool night;
  final Animation<double> clock;
  final Palette c;

  Color get _front => c.night ? const Color(0xFFB9C7D2) : const Color(0xFFC3D0DA);
  Color get _back => c.night ? const Color(0xFF7C8D9A) : const Color(0xFF9DAEBB);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, t = clock.value;
    final sway = math.sin(t * math.pi * 2) * s * .025;
    switch (kind) {
      case WeatherKind.clear:
        _sky(canvas, Offset(s * .5, s * .5), s * .21, s, t);
      case WeatherKind.partly:
        _sky(canvas, Offset(s * .64, s * .36), s * .16, s, t);
        _cloud(canvas, Offset(s * .42 + sway, s * .62), s * .66, _front);
      case WeatherKind.cloudy:
        _cloud(canvas, Offset(s * .62 - sway, s * .42), s * .52, _back);
        _cloud(canvas, Offset(s * .44 + sway, s * .6), s * .7, _front);
      case WeatherKind.fog:
        _cloud(canvas, Offset(s * .5, s * .4), s * .66, _front);
        final pen = _pen(_back, s * .05);
        for (var i = 0; i < 3; i++) {
          final x = math.sin(t * math.pi * 2 + i * 2) * s * .06;
          final half = s * (.34 - i * .06);
          canvas.drawLine(
            Offset(s * .5 - half + x, s * (.66 + i * .11)),
            Offset(s * .5 + half + x, s * (.66 + i * .11)),
            pen,
          );
        }
      case WeatherKind.drizzle:
        _drops(canvas, s, t, count: 3, speed: 9, length: .07);
        _cloud(canvas, Offset(s * .5 + sway, s * .42), s * .74, _front);
      case WeatherKind.rain:
        _drops(canvas, s, t, count: 5, speed: 16, length: .14);
        _cloud(canvas, Offset(s * .5 + sway, s * .42), s * .74, _back);
      case WeatherKind.snow:
        for (var i = 0; i < 5; i++) {
          final f = (t * 5 + i * .37) % 1;
          final p = Offset(
            s * (.24 + i * .13) + math.sin(f * 6 + i) * s * .03,
            s * lerp(.52, .96, f),
          );
          canvas.drawCircle(
            p,
            s * .034,
            Paint()
              ..color = (c.night ? Colors.white : c.info).withValues(alpha: math.sin(f * math.pi)),
          );
        }
        _cloud(canvas, Offset(s * .5 + sway, s * .42), s * .74, _front);
      case WeatherKind.thunder:
        _drops(canvas, s, t, count: 3, speed: 16, length: .12);
        _cloud(canvas, Offset(s * .5, s * .4), s * .76, _back);
        // Two quick flashes every few seconds.
        final beat = (t * 4) % 1;
        final flash = beat < .06 || (beat > .11 && beat < .18) ? 1.0 : .82;
        canvas.drawPath(
          Path()..addPolygon([
            Offset(s * .54, s * .46),
            Offset(s * .38, s * .72),
            Offset(s * .49, s * .72),
            Offset(s * .44, s * .96),
            Offset(s * .64, s * .64),
            Offset(s * .52, s * .64),
            Offset(s * .60, s * .46),
          ], true),
          Paint()..color = Color.lerp(c.sun, Colors.white, flash == 1 ? .55 : 0)!,
        );
    }
  }

  void _sky(Canvas canvas, Offset mid, double r, double s, double t) =>
      night ? _moon(canvas, mid, r, s, t) : _sun(canvas, mid, r, t);

  void _sun(Canvas canvas, Offset mid, double r, double t) {
    final pen = _pen(c.sun, r * .24);
    for (var i = 0; i < 8; i++) {
      final a = i / 8 * math.pi * 2 + t * math.pi * .5;
      final d = Offset(math.cos(a), math.sin(a));
      final breathe = 1 + .06 * math.sin(t * math.pi * 8 + i);
      canvas.drawLine(mid + d * r * 1.42, mid + d * r * 1.86 * breathe, pen);
    }
    canvas.drawCircle(mid, r, Paint()..color = c.sun);
  }

  void _moon(Canvas canvas, Offset mid, double r, double s, double t) {
    final big = r * 1.25;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: mid, radius: big)),
        Path()..addOval(
          Rect.fromCircle(center: mid + Offset(big * .52, -big * .34), radius: big * .86),
        ),
      ),
      Paint()..color = c.night ? const Color(0xFFF3EBD2) : const Color(0xFF6F7FA6),
    );
    for (final (i, at) in [Offset(big * .95, -big * .1), Offset(big * .42, -big * .62)].indexed) {
      canvas.drawCircle(
        mid + at,
        s * .022,
        Paint()
          ..color = c.sun.withValues(alpha: clamp01(.55 + .45 * math.sin(t * math.pi * 8 + i * 2))),
      );
    }
  }

  /// A cloud [w] wide, sitting on [foot].
  void _cloud(Canvas canvas, Offset foot, double w, Color color) {
    final x = foot.dx - w / 2, y = foot.dy;
    final path = Path()
      ..addOval(Rect.fromCircle(center: Offset(x + w * .24, y - w * .02), radius: w * .19))
      ..addOval(Rect.fromCircle(center: Offset(x + w * .48, y - w * .15), radius: w * .25))
      ..addOval(Rect.fromCircle(center: Offset(x + w * .76, y - w * .03), radius: w * .20))
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + w * .06, y - w * .06, w * .88, w * .23),
          Radius.circular(w * .115),
        ),
      );
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drops(
    Canvas canvas,
    double s,
    double t, {
    required int count,
    required double speed,
    required double length,
  }) {
    final pen = _pen(c.info, s * .042);
    for (var i = 0; i < count; i++) {
      final f = (t * speed + i * .41) % 1;
      final x = s * (.26 + .5 * i / (count - 1)) - f * s * .05;
      final y = s * lerp(.52, .92, f);
      canvas.drawLine(
        Offset(x, y),
        Offset(x - s * length * .25, y + s * length),
        pen..color = c.info.withValues(alpha: clamp01(math.sin(f * math.pi) * 1.3)),
      );
    }
  }

  Paint _pen(Color color, double width) => Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_GlyphPainter old) => old.kind != kind || old.night != night || old.c != c;
}
