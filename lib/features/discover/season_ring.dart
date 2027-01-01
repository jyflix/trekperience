import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// How many treks are at their best in each month, January first.
List<int> treksByMonth(Iterable<Trek> treks) => [
  for (var month = 1; month <= 12; month++) treks.where((trek) => trek.isInSeason(month)).length,
];

/// A wheel of twelve months in six seasons, with the sun standing behind the
/// one at the top. The marks along its rim rise with the number of treks that
/// are at their best.
class SeasonRing {
  SeasonRing({
    required this.turn,
    required this.counts,
    required this.now,
    required this.palette,
    required this.scaler,
  });

  /// Which month is at the top: 0 is January, 11 December, and it runs on past
  /// both ends.
  final ValueListenable<double> turn;
  final List<int> counts;

  /// The real month, 1 to 12. Carries the same small sun as a season strip.
  final int now;
  final Palette palette;
  final TextScaler scaler;

  /// What the rim, the months and the seasons take off the radius.
  static const double rim = 20, months = 26, seasons = 24;

  /// Radius of the sun and of its glow, as shares of the wheel's. The glow
  /// needs that much room above the wheel.
  static const double sun = .092, sunGlow = .17;

  /// Radius of the hole in the middle of a wheel of [radius].
  static double hole(double radius) => radius - rim - months - seasons;

  static const _step = math.pi / 6;

  late final _months = [
    for (var m = 1; m <= 12; m++)
      (
        quiet: _words(
          Format.monthShort(m),
          Type.smallStrong.vary(width: 88).copyWith(color: palette.inkSoft),
        ),
        loud: _words(
          Format.monthShort(m),
          Type.smallStrong.vary(weight: 760, width: 96).copyWith(color: palette.ink),
        ),
      ),
  ];
  late final _ritus = [
    for (final ritu in Ritu.values)
      (
        quiet: _words(ritu.devanagari, Type.hindi(12.5).copyWith(color: palette.inkFaint)),
        loud: _words(
          ritu.devanagari,
          Type.hindi(12.5, weight: 700).copyWith(color: palette.sunInk),
        ),
      ),
  ];

  TextPainter _words(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  void dispose() {
    for (final (:quiet, :loud) in [..._months, ..._ritus]) {
      quiet.dispose();
      loud.dispose();
    }
  }

  /// 1 when [month] (0 to 11) stands under the sun, 0 from [reach] months away.
  double _near(double month, double reach) => clamp01(1 - _away(month) / reach);

  double _away(double month) {
    final away = (month - turn.value) % 12;
    return away > 6 ? 12 - away : away;
  }

  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final centre = size.center(Offset.zero);
    _sun(canvas, centre, radius);
    canvas
      ..drawCircle(centre, radius, Paint()..color = palette.surface)
      ..drawCircle(
        centre,
        radius - .5,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = palette.line,
      )
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(-turn.value * _step);
    _marks(canvas, radius);
    _names(canvas, radius);
    canvas.restore();
  }

  void _sun(Canvas canvas, Offset centre, double radius) {
    final at = centre - Offset(0, radius - 1);
    final r = radius * sun, glow = Rect.fromCircle(center: at, radius: radius * sunGlow);
    canvas
      ..drawCircle(
        at,
        radius * sunGlow,
        Paint()
          ..shader = RadialGradient(
            colors: [palette.sun.withValues(alpha: .45), palette.sun.withValues(alpha: 0)],
          ).createShader(glow),
      )
      ..drawCircle(at, r, Paint()..color = palette.sun);
  }

  void _marks(Canvas canvas, double radius) {
    const perMonth = 9;
    final most = counts.reduce(math.max);
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    for (var i = 0; i < 12 * perMonth; i++) {
      final month = i / perMonth;
      final a = month.floor() % 12, b = (a + 1) % 12;
      final f = month - month.floor();
      final eased = f * f * (3 - 2 * f);
      final many = most == 0 ? 0.0 : lerp(counts[a] / 1, counts[b] / 1, eased) / most;
      final near = _near(month, .62);
      final angle = month * _step - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      const outer = 7.0;
      pen.color = Color.lerp(palette.inkFaint.withValues(alpha: .6), palette.sunInk, near)!;
      canvas.drawLine(
        direction * (radius - outer),
        direction * (radius - outer - 2 - many * (rim - outer)),
        pen,
      );
    }
  }

  void _names(Canvas canvas, double radius) {
    final monthAt = radius - rim - months * .56;
    final rituAt = radius - rim - months - seasons * .46;
    for (var m = 0; m < 12; m++) {
      final near = _near(m.toDouble(), .8);
      _word(canvas, _months[m], m * _step, monthAt, near > .5, 1 + near * .3);
      if (m + 1 == now) {
        canvas.drawCircle(
          _at(m * _step, monthAt - 12.5 - near * 2.5),
          2.4,
          Paint()..color = palette.sunInk,
        );
      }
    }
    final line = Paint()
      ..color = palette.line
      ..strokeWidth = 1;
    for (final (i, ritu) in Ritu.values.indexed) {
      final middle = ritu.months.first - 1 + .5;
      _word(canvas, _ritus[i], middle * _step, rituAt, _away(middle) <= 1, 1);
      final edge = (middle + 1) * _step;
      canvas.drawLine(_at(edge, hole(radius) + 5), _at(edge, radius - rim - 3), line);
    }
  }

  /// [angle] runs clockwise from the top.
  static Offset _at(double angle, double radius) =>
      Offset(math.sin(angle), -math.cos(angle)) * radius;

  void _word(
    Canvas canvas,
    ({TextPainter quiet, TextPainter loud}) word,
    double angle,
    double radius,
    bool loud,
    double scale,
  ) {
    final at = _at(angle, radius);
    final painter = loud ? word.loud : word.quiet;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..scale(scale);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }
}

class SeasonRingPainter extends CustomPainter {
  SeasonRingPainter(this.ring) : super(repaint: ring.turn);

  final SeasonRing ring;

  @override
  void paint(Canvas canvas, Size size) => ring.paint(canvas, size);

  @override
  bool shouldRepaint(SeasonRingPainter old) => old.ring != ring;
}

/// The wheel at the size of a thumb, for a row that leads to the big one. It
/// shows the year as six arcs with the sun behind the one it is now.
class SeasonMark extends StatelessWidget {
  const SeasonMark({required this.month, this.size = 54, super.key});

  final int month;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MarkPainter(month, context.palette));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.month, this.c);

  final int month;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(const Offset(0, 3));
    final radius = size.shortestSide / 2 - 6;
    canvas.drawCircle(centre - Offset(0, radius - 2), 9, Paint()..color = c.sun);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    final arc = Rect.fromCircle(center: centre, radius: radius - 4.5);
    canvas.drawCircle(centre, radius + 1.5, Paint()..color = c.ground);
    for (final ritu in Ritu.values) {
      final from = (ritu.months.first - month - .5) * math.pi / 6 - math.pi / 2;
      canvas.drawArc(
        arc,
        from + .06,
        math.pi / 3 - .12,
        false,
        pen..color = ritu.months.contains(month) ? c.ink : c.line,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.month != month || old.c != c;
}
