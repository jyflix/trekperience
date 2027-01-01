import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/scenery/scene_spec.dart' show Air;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/word_cache.dart';
import '../../core/util/format.dart';
import '../../data/weather/weather.dart';
import 'sun_time.dart';

/// One day from midnight to midnight: its sky from left to right, and how the
/// cold lets go and comes back. Sliding along it moves the light in the scene
/// above.
class HourRibbon extends StatefulWidget {
  const HourRibbon({required this.day, required this.time, super.key});

  final WeatherDay day;
  final SunTime time;

  @override
  State<HourRibbon> createState() => _HourRibbonState();
}

class _HourRibbonState extends State<HourRibbon> {
  final _words = WordCache();

  static const _height = 112.0;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _to(double x, double width) => widget.time.set(clamp01(x / width) * 23.98);

  void _leave([_]) => widget.time.release(home: false);

  @override
  Widget build(BuildContext context) {
    final time = widget.time;
    return LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: time,
        builder: (context, child) => Semantics(
          container: true,
          slider: true,
          label: 'Hour of the day',
          value: '${time.label}, ${hourInWords(widget.day, time.clock)}',
          increasedValue: time.day.label(time.day.later(time.clock)),
          decreasedValue: time.day.label(time.day.earlier(time.clock)),
          onIncrease: () => time.step(forwards: true, home: false),
          onDecrease: () => time.step(forwards: false, home: false),
          excludeSemantics: true,
          child: child,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            time.grab();
            _to(d.localPosition.dx, box.maxWidth);
          },
          onTapUp: _leave,
          onHorizontalDragStart: (d) {
            time.grab();
            _to(d.localPosition.dx, box.maxWidth);
          },
          onHorizontalDragUpdate: (d) => _to(d.localPosition.dx, box.maxWidth),
          onHorizontalDragEnd: _leave,
          onHorizontalDragCancel: () {
            if (time.held) _leave();
          },
          // Another day changes its sky and its curve without a cut.
          child: TweenAnimationBuilder<double>(
            key: ValueKey(widget.day.date),
            tween: Tween(begin: Motion.reduced(context) ? 1 : 0, end: 1),
            duration: Motion.settle,
            curve: Motion.ascend,
            builder: (context, t, _) => RepaintBoundary(
              child: CustomPaint(
                size: Size(box.maxWidth, _height),
                painter: _RibbonPainter(
                  day: widget.day,
                  time: time,
                  air: widget.day.kind.air,
                  rise: t,
                  scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25),
                  words: _words,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The weather of [day] when a watch shows [clock].
WeatherNow weatherAt(WeatherDay day, double clock) {
  final minutes = ((clock % 24) * 60).round() % (24 * 60);
  return day.at(DateTime(day.date.year, day.date.month, day.date.day, minutes ~/ 60, minutes % 60));
}

/// "about −6 degrees, feels like −12".
String hourInWords(WeatherDay day, double clock) {
  final now = weatherAt(day, clock);
  final feels = now.feelsC.round() == now.tempC.round()
      ? ''
      : ', feels like ${Format.degrees(now.feelsC)}';
  return 'about ${Format.degrees(now.tempC)}$feels';
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter({
    required this.day,
    required this.time,
    required this.air,
    required this.rise,
    required this.scaler,
    required this.words,
  }) : super(repaint: time);

  final WeatherDay day;
  final SunTime time;
  final Air air;

  /// 0 when the curve is still flat, 1 when it stands.
  final double rise;
  final TextScaler scaler;
  final WordCache words;

  static const _top = 40.0, _bottom = 34.0;

  double _y(double clock, Size size) {
    final now = weatherAt(day, clock);
    final range = math.max(1, day.maxC - day.minC);
    final share = clamp01((now.tempC - day.minC) / range) * rise;
    return size.height - _bottom - share * (size.height - _top - _bottom);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(Corners.card));
    const steps = 24;
    canvas
      ..save()
      ..clipRRect(box)
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            colors: [for (var i = 0; i <= steps; i++) _sky(24 * i / steps)],
            stops: [for (var i = 0; i <= steps; i++) i / steps],
          ).createShader(Offset.zero & size),
      );

    for (var i = 0; i < 26; i++) {
      final u = (i * .6180339887) % 1, v = (i * .7548776662) % 1;
      final night = Light.at(time.day.painted(u * 24), air).night;
      if (night < .5) continue;
      canvas.drawCircle(
        Offset(u * w, 5 + v * (size.height - 30)),
        .6 + (i % 3) * .3,
        Paint()..color = Colors.white.withValues(alpha: .7 * night * (air == Air.clear ? 1 : .35)),
      );
    }

    final line = Path();
    for (var i = 0; i <= 96; i++) {
      final x = w * i / 96, y = _y(24 * i / 96 * .9999, size);
      i == 0 ? line.moveTo(x, y) : line.lineTo(x, y);
    }
    canvas
      ..drawPath(
        Path.from(line)
          ..lineTo(w, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = const Color(0xFF0B1822).withValues(alpha: .3),
      )
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Colors.white.withValues(alpha: .9),
      );

    final clock = time.clock % 24;
    final x = clock / 24 * w;
    // When the sun is up, and the hours that stand for it.
    for (final (at, moment) in [(time.day.rise, day.sunrise), (time.day.set, day.sunset)]) {
      final label = words.of(Format.time(moment), Type.caption.tint(Colors.white), scaler: scaler);
      final mid = at / 24 * w;
      canvas.drawLine(
        Offset(mid, size.height - 24),
        Offset(mid, size.height),
        Paint()
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: .55),
      );
      // On the dark side of the line, where nothing else is.
      final left = (at < 12 ? mid - 7 - label.width : mid + 7).clamp(8.0, w - label.width - 8);
      label.paint(canvas, Offset(left, size.height - 8 - label.height));
    }

    final y = _y(clock, size);
    canvas.drawLine(
      Offset(x, y),
      Offset(x, size.height),
      Paint()
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: .5),
    );
    canvas.restore();

    final isDay = time.day.isDay(clock);
    final grow = 1 + .2 * Curves.easeOut.transform(time.touch.value);
    canvas
      ..drawCircle(Offset(x, y), 13 * grow, Paint()..color = const Color(0xFF14202A))
      ..drawCircle(
        Offset(x, y),
        10 * grow,
        Paint()..color = isDay ? const Color(0xFFFFC426) : const Color(0xFFF7F4E6),
      );
    if (!isDay) {
      canvas.drawCircle(
        Offset(x + 3.4 * grow, y - 2.4 * grow),
        7.4 * grow,
        Paint()..color = const Color(0xFF14202A),
      );
    }

    // The degrees ride along, on whichever side has room.
    final label = words.of(
      Format.degrees(weatherAt(day, clock).tempC),
      Type.figure(20).tint(Colors.white),
      scaler: scaler,
    );
    final left = (x - label.width / 2).clamp(8.0, w - label.width - 8);
    final plate = Rect.fromLTWH(
      left - 7,
      y - 20 - label.height - 6,
      label.width + 14,
      label.height + 7,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(plate, const Radius.circular(8)),
      Paint()..color = const Color(0xFF14202A).withValues(alpha: .72),
    );
    label.paint(canvas, plate.topLeft + const Offset(7, 3.5));
  }

  Color _sky(double clock) {
    final light = Light.at(time.day.painted(math.min(clock, 23.99)), air);
    // A little deeper than the sky itself, so that white words hold on it.
    return Color.lerp(Color.lerp(light.skyTop, light.skyMid, .35), const Color(0xFF0B1822), .16)!;
  }

  @override
  bool shouldRepaint(_RibbonPainter old) =>
      old.day != day || old.rise != rise || old.scaler != scaler || old.time != time;
}
