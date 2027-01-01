import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/turn.dart';
import 'moon_disc.dart';
import 'sky_light.dart';
import 'sky_motion.dart';

/// The night from sunset to sunrise, lying along the bottom. Draw a finger
/// along it and the sky turns.
///
/// The pale line is the Moon's height, so the dark hours without it are easy to
/// find.
class NightStrip extends StatefulWidget {
  const NightStrip({required this.motion, required this.onScrub, super.key});

  final SkyMotion motion;

  /// The finger has taken hold of the time.
  final VoidCallback onScrub;

  @override
  State<NightStrip> createState() => _NightStripState();
}

class _NightStripState extends State<NightStrip> {
  int _hour = -1;

  void _to(double x, double width) {
    final share = clamp01((x - _inset) / (width - 2 * _inset));
    widget.onScrub();
    widget.motion.scrubTo(share);
    final hour = widget.motion.goal.hour;
    if (_hour != -1 && hour != _hour) Haptics.tick();
    _hour = hour;
  }

  void _nudge(int minutes) {
    final motion = widget.motion;
    final night = motion.night;
    widget.onScrub();
    motion.scrubTo(night.share(motion.goal.add(Duration(minutes: minutes))));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ListenableBuilder(
      listenable: widget.motion,
      builder: (context, child) => Semantics(
        slider: true,
        label: 'Time of night',
        value: Format.time(widget.motion.goal),
        increasedValue: 'half an hour later',
        decreasedValue: 'half an hour earlier',
        onIncrease: () => _nudge(30),
        onDecrease: () => _nudge(-30),
        child: child,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (d) => _to(d.localPosition.dx, box.maxWidth),
        onHorizontalDragStart: (d) {
          _hour = -1;
          _to(d.localPosition.dx, box.maxWidth);
        },
        onHorizontalDragUpdate: (d) => _to(d.localPosition.dx, box.maxWidth),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(box.maxWidth, 46 + 20 * MediaQuery.textScalerOf(context).scale(1)),
            painter: _StripPainter(
              motion: widget.motion,
              sun: context.palette.sun,
              scaler: MediaQuery.textScalerOf(context),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Room for the handle to hang over at both ends.
const _inset = 5.0;

class _StripPainter extends CustomPainter {
  _StripPainter({required this.motion, required this.sun, required this.scaler})
    : super(repaint: motion);

  final SkyMotion motion;
  final Color sun;
  final TextScaler scaler;

  static const _tall = 42.0;

  // The night itself only changes with the camp or the date.
  SkyNight? _night;
  List<Color> _colours = const [];
  List<(double, double, double)> _moon = const [];
  List<(double, TextPainter)> _hours = const [];

  void _prepare(Size size) {
    final night = motion.night;
    if (identical(night, _night)) return;
    _night = night;
    _colours = [
      for (var i = 0; i <= 24; i++)
        SkyLight.of(SkyMoment(night.camp, night.at(i / 24))).at(
          // Where the Sun is, and there the colour is.
          i < 12 ? 4.4 : 1.9,
          .1,
        ),
    ];
    _moon = [
      for (var i = 0; i <= 60; i++)
        if (SkyMoment(night.camp, night.at(i / 60)) case final sky)
          (i / 60, degrees(sky.moon.altitude), sky.lit),
    ];
    final first = night.sunset;
    final all = <DateTime>[
      for (var h = 1; h <= 14; h++) DateTime(first.year, first.month, first.day, first.hour + h),
    ];
    final every = size.width / scaler.scale(1) < 290 ? 3 : 2;
    _hours = [
      for (final hour in all)
        if (hour.hour % every == 0)
          if (night.share(hour) case final t when t > .04 && t < .96)
            (
              t,
              TextPainter(
                text: TextSpan(
                  text:
                      '${hour.hour % 12 == 0 ? 12 : hour.hour % 12} ${hour.hour < 12 ? 'am' : 'pm'}',
                  style: Type.caption.copyWith(color: const Color(0xFFB4C2D6)),
                ),
                textDirection: TextDirection.ltr,
                textScaler: scaler,
              )..layout(),
            ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    _prepare(size);
    final wide = size.width - 2 * _inset;
    final bar = RRect.fromRectAndRadius(
      Rect.fromLTWH(_inset, 2, wide, _tall),
      const Radius.circular(12),
    );
    canvas
      ..save()
      ..clipRRect(bar)
      ..drawRRect(
        bar,
        Paint()
          ..shader = ui.Gradient.linear(
            bar.outerRect.centerLeft,
            bar.outerRect.centerRight,
            _colours,
            [for (var i = 0; i < _colours.length; i++) i / (_colours.length - 1)],
          ),
      );

    // Half the strip is 90 degrees of sky.
    final foot = 2 + _tall - 3;
    Offset spot(double t, double height) =>
        Offset(_inset + t * wide, foot - math.sin(radians(height)) * (_tall - 12));
    final path = Path();
    var open = false;
    for (final (t, height, _) in _moon) {
      if (height < 0) {
        open = false;
        continue;
      }
      final p = spot(t, height);
      open ? path.lineTo(p.dx, p.dy) : path.moveTo(p.dx, p.dy);
      open = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFE9EDF8).withValues(alpha: .55),
    );
    for (final (t, _) in _hours) {
      final x = _inset + t * wide;
      canvas.drawLine(
        Offset(x, 2 + _tall - 5),
        Offset(x, 2 + _tall),
        Paint()..color = const Color(0x88FFFFFF),
      );
    }
    canvas
      ..restore()
      ..drawRRect(
        bar.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x2EFFFFFF),
      );

    for (final (t, text) in _hours) {
      text.paint(canvas, Offset(_inset + t * wide - text.width / 2, _tall + 7));
    }

    final now = motion.night.share(motion.goal).clamp(0.0, 1.0);
    final x = _inset + now * wide;
    final sky = motion.sky;
    if (sky.moonIsUp) {
      paintMoon(
        canvas,
        spot(now, degrees(sky.moon.altitude)),
        radius: 5,
        lit: sky.lit,
        // As it looks to someone facing south: a growing Moon is lit from the
        // right.
        towardsSun: sky.sun.cross(sky.moon).dot(sky.pole) > 0 ? 0 : math.pi,
        glow: .2,
      );
    }
    canvas
      ..drawLine(
        Offset(x, 0),
        Offset(x, _tall + 4),
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = sun,
      )
      ..drawCircle(Offset(x, _tall + 4), 5, Paint()..color = sun);
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.motion != motion || old.sun != sun || old.scaler != scaler;
}
