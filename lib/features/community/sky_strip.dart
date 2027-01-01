import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';

/// A whole day as a strip of sky, with the sun or the moon as its handle.
class SkyStrip extends StatelessWidget {
  const SkyStrip({required this.hour, required this.air, required this.onChanged, super.key});

  final ValueNotifier<double> hour;

  /// Weather greys the strip the way it greys the sky.
  final Air air;
  final ValueChanged<double> onChanged;

  /// The strip runs from the last of the night to midnight.
  static const first = 4.0, last = 24.0;

  static const _knob = 15.0;

  static double clampHour(double hour) => (hour < first ? hour + 24 : hour).clamp(first, last);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final run = box.maxWidth - _knob * 2;
      double at(double x) => clampHour(lerp(first, last, clamp01((x - _knob) / run)));
      return ValueListenableBuilder(
        valueListenable: hour,
        builder: (context, now, _) => Semantics(
          slider: true,
          label: 'Time of day',
          value: '${lightWord(now)}, ${clockWords(now)}',
          increasedValue: clockWords(clampHour(now + 1)),
          decreasedValue: clockWords(math.max(first, now - 1)),
          onIncrease: () => onChanged(math.min(last, now + 1)),
          onDecrease: () => onChanged(math.max(first, now - 1)),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.35,
                child: Row(
                  children: [
                    Expanded(child: Text(lightWord(now), style: Type.smallStrong.ink(context))),
                    Text(clockWords(now), style: Type.small.soft(context)),
                  ],
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (touch) => onChanged(at(touch.localPosition.dx)),
                onHorizontalDragStart: (touch) => onChanged(at(touch.localPosition.dx)),
                onHorizontalDragUpdate: (touch) => onChanged(at(touch.localPosition.dx)),
                child: CustomPaint(
                  size: const Size(double.infinity, 46),
                  painter: _DayPainter(now, air),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Calls [tick] whenever the hand passes a full hour.
class HourTicks {
  int? _last;

  void pass(double hour) {
    final now = hour.floor();
    if (_last != null && _last != now) Haptics.tick();
    _last = now;
  }
}

/// What people call this part of the day.
String lightWord(double hour) => switch (hour) {
  < 5.2 => 'Before dawn',
  < 5.9 => 'First light',
  < 7 => 'Sunrise',
  < 11 => 'Morning',
  < 13.5 => 'Midday',
  < 16.4 => 'Afternoon',
  < 17.9 => 'Golden light',
  < 18.9 => 'Sunset',
  < 19.9 => 'Dusk',
  _ => 'Night',
};

String clockWords(double hour) {
  final minutes = (hour * 60 / 5).round() * 5;
  return Format.time(DateTime(2000, 1, 1, minutes ~/ 60 % 24, minutes % 60));
}

class _DayPainter extends CustomPainter {
  _DayPainter(this.hour, this.air);

  final double hour;
  final Air air;

  @override
  void paint(Canvas canvas, Size size) {
    const knob = SkyStrip._knob;
    final mid = size.height / 2;
    final track = Rect.fromLTRB(0, mid - 11, size.width, mid + 11);
    final strip = RRect.fromRectAndRadius(track, const Radius.circular(11));
    const steps = 20;
    canvas
      ..drawRRect(
        strip,
        Paint()
          ..shader = LinearGradient(
            colors: [
              for (var i = 0; i <= steps; i++)
                Light.at(lerp(SkyStrip.first, SkyStrip.last, i / steps), air).skyMid,
            ],
          ).createShader(track),
      )
      ..save()
      ..clipRRect(strip);
    final star = Paint()..color = Colors.white.withValues(alpha: .7);
    for (final (x, y, r) in const [
      (.018, .3, .8), (.05, .62, 1.0), (.83, .35, .9), (.87, .7, 1.0), //
      (.905, .28, 1.1), (.94, .6, .8), (.975, .4, 1.0),
    ]) {
      canvas.drawCircle(Offset(size.width * x, track.top + track.height * y), r, star);
    }
    canvas.restore();

    final t = clamp01((hour - SkyStrip.first) / (SkyStrip.last - SkyStrip.first));
    final at = Offset(lerp(knob, size.width - knob, t), mid);
    final night = Light.at(hour).night;
    final body = Color.lerp(
      const Color(0xFFFFC426),
      const Color(0xFFF3F0E2),
      clamp01(night * 1.6),
    )!;
    canvas
      ..drawCircle(
        at.translate(0, 1.5),
        knob + 1,
        Paint()
          ..color = const Color(0x55081420)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawCircle(at, knob, Paint()..color = Colors.white)
      ..drawCircle(at, knob - 3, Paint()..color = body);
    if (night > .5) {
      final grey = Paint()..color = const Color(0xFFD5D0BC);
      canvas
        ..drawCircle(at.translate(-3.5, -3), 2.6, grey)
        ..drawCircle(at.translate(3.5, 1.5), 1.8, grey)
        ..drawCircle(at.translate(-1.5, 5), 1.4, grey);
    }
  }

  @override
  bool shouldRepaint(_DayPainter old) => old.hour != hour || old.air != air;
}
