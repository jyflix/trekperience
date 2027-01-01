import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'trail_plan.dart';

/// How much of the day is left against how far it still is to a bed, drawn as
/// the sun on its way down and said in words.
class DaylightCard extends ConsumerWidget {
  const DaylightCard({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(clockProvider);
    final day = ref.watch(
      myLiveTrekProvider.select((live) {
        final now = clock();
        final light = daylightOf(live, trek, now);
        final words = DaylightWords.of(live, trek, light, now);
        final hour = live.hour ?? now.hour + now.minute / 60;
        final arrive = light.turnBackBy ?? light.sun.sunset.subtract(light.spare);
        return (
          headline: words.headline,
          detail: words.detail,
          isLate: words.isLate,
          sunrise: _hours(light.sun.sunrise),
          sunset: _hours(light.sun.sunset),
          hour: (hour * 20).round() / 20,
          // The moment to turn round, or the moment they reach the next camp.
          mark: light.towards == null || light.isDark || live.isNight
              ? null
              : (_hours(arrive) * 20).round() / 20,
          turning: light.turnBackBy != null,
        );
      }),
    );
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 104,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: day.hour),
              duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 240),
              builder: (_, hour, _) => CustomPaint(
                size: Size.infinite,
                painter: _ArcPainter(
                  hour: hour,
                  sunrise: day.sunrise,
                  sunset: day.sunset,
                  mark: day.mark,
                  turning: day.turning,
                  isLate: day.isLate,
                  c: c,
                  scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (day.isLate) ...[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.warning_amber_rounded, size: 21, color: c.warn),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                day.headline,
                style: Type.heading.copyWith(color: day.isLate ? c.warn : c.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(day.detail, style: Type.body.soft(context)),
      ],
    );
  }

  static double _hours(DateTime time) => time.hour + time.minute / 60;
}

/// The day as a hill the sun rolls over, with the night beyond it. A tent
/// stands at the hour they get in; on a day trek a post stands at the hour to
/// turn round.
class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.hour,
    required this.sunrise,
    required this.sunset,
    required this.mark,
    required this.turning,
    required this.isLate,
    required this.c,
    required this.scaler,
  });

  final double hour, sunrise, sunset;
  final double? mark;
  final bool turning, isLate;
  final Palette c;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height - 21;
    final from = size.width * .03, to = size.width * .80;
    final tall = ground - 15;
    double x(double h) => lerp(from, to, (h - sunrise) / (sunset - sunrise));
    Offset sky(double h) {
      final t = (h - sunrise) / (sunset - sunrise);
      return Offset(x(h), ground - math.sin(clamp01(t) * math.pi) * tall);
    }

    Path arc(double a, double b) {
      final path = Path()..moveTo(sky(a).dx, sky(a).dy);
      for (var i = 1; i <= 40; i++) {
        final p = sky(lerp(a, b, i / 40));
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    // Night, from sunset to the edge.
    final dark = Rect.fromLTRB(to, 8, size.width, ground);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        dark,
        topRight: const Radius.circular(14),
        topLeft: const Radius.circular(14),
      ),
      Paint()..color = c.night ? const Color(0xFF1B2A55) : const Color(0xFF22345F),
    );
    final star = Paint()..color = const Color(0xFFE9EEFF);
    for (final (u, v, r) in const [
      (.25, .30, 1.3),
      (.62, .18, 1.0),
      (.78, .52, 1.4),
      (.4, .6, .9),
    ]) {
      canvas.drawCircle(
        Offset(lerp(dark.left, dark.right, u), lerp(dark.top, dark.bottom, v)),
        r,
        star,
      );
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      arc(sunrise, sunset),
      line
        ..strokeWidth = 3
        ..color = c.line,
    );
    final now = hour.clamp(sunrise, sunset);
    if (now > sunrise) {
      canvas.drawPath(
        arc(sunrise, now),
        line
          ..strokeWidth = 3
          ..color = c.sun,
      );
    }
    canvas.drawLine(
      Offset(0, ground),
      Offset(size.width, ground),
      line
        ..strokeWidth = 1.4
        ..color = c.inkFaint,
    );

    if (mark case final h?) {
      final at = Offset(x(h).clamp(from + 12, size.width - 16), ground);
      final light = Light.at(h > sunset ? 21 : 10);
      if (turning) {
        _post(canvas, at);
      } else {
        Landmarks.tent(canvas, light, at, 27, const Color(0xFFE8662B), 0);
      }
    }

    if (hour >= sunrise && hour <= sunset) {
      final sun = sky(hour);
      canvas
        ..drawCircle(sun, 13, Paint()..color = c.ground)
        ..drawCircle(sun, 10, Paint()..color = c.sun);
    } else {
      // Down: a moon over the dark part.
      final moon = Offset(lerp(dark.left, dark.right, .5), lerp(dark.top, dark.bottom, .42));
      canvas.drawCircle(moon, 9, Paint()..color = const Color(0xFFF3F0E0));
    }

    _text(canvas, _clock(sunrise), Offset(0, ground + 5), TextAlign.left, size.width * .4);
    _text(canvas, _clock(sunset), Offset(to, ground + 5), TextAlign.center, 90);
  }

  /// A signpost with an arrow back the way they came.
  void _post(Canvas canvas, Offset foot) {
    final pen = Paint()
      ..color = c.ink
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(foot, foot.translate(0, -30), pen);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx + 9, foot.dy - 31)
        ..lineTo(foot.dx - 10, foot.dy - 31)
        ..lineTo(foot.dx - 17, foot.dy - 24.5)
        ..lineTo(foot.dx - 10, foot.dy - 18)
        ..lineTo(foot.dx + 9, foot.dy - 18)
        ..close(),
      Paint()..color = isLate ? c.warn : c.ink,
    );
  }

  void _text(Canvas canvas, String text, Offset at, TextAlign align, double room) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: Type.caption.copyWith(color: c.inkSoft),
      ),
      textDirection: ui.TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout(maxWidth: room);
    p
      ..paint(canvas, align == TextAlign.center ? at.translate(-p.width / 2, 0) : at)
      ..dispose();
  }

  static String _clock(double hour) =>
      Format.time(DateTime(2000, 1, 1, hour.floor(), (hour % 1 * 60).round()));

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.hour != hour ||
      old.mark != mark ||
      old.turning != turning ||
      old.isLate != isLate ||
      old.sunset != sunset ||
      old.c != c ||
      old.scaler != scaler;
}
