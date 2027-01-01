import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/util/format.dart';
import '../../data/store/revenue.dart';
import '../../domain/domain.dart';

/// Takings of one month added up day by day. The first entry is the first of
/// the month, the last is the whole month.
List<int> runningTakings(Iterable<Booking> bookings, DateTime month) {
  final sums = List.filled(DateTime(month.year, month.month + 1, 0).day, 0);
  for (final booking in bookings) {
    final at = booking.createdAt;
    if (at.year == month.year && at.month == month.month) sums[at.day - 1] += takingsOf(booking);
  }
  for (var i = 1; i < sums.length; i++) {
    sums[i] += sums[i - 1];
  }
  return sums;
}

/// This month against last, day for day.
///
/// Comparing nine days of January with the whole of December would say nothing,
/// so both months run from their first and the figures are for the same day.
/// Drag across to read any other.
class EarningsRace extends StatefulWidget {
  const EarningsRace({required this.bookings, required this.now, super.key});

  final List<Booking> bookings;
  final DateTime now;

  @override
  State<EarningsRace> createState() => _EarningsRaceState();
}

class _EarningsRaceState extends State<EarningsRace> {
  /// The day under the finger, from 1. Null rests on today.
  int? _day;

  void _pick(double x, double width) {
    final day = (x / width * 31).floor().clamp(0, 30) + 1;
    if (day == _day) return;
    Haptics.tick();
    setState(() => _day = day);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final now = widget.now;
    final month = DateTime(now.year, now.month), last = DateTime(now.year, now.month - 1);
    final these = runningTakings(widget.bookings, month).take(now.day).toList();
    final those = runningTakings(widget.bookings, last);
    final day = _day ?? now.day;
    final soFar = these[math.min(day, these.length) - 1];
    final then = those[math.min(day, those.length) - 1];
    final tone = ChartTones.of(context).first;
    String on(DateTime m, int day, int days) =>
        '${math.min(day, days)} ${Format.monthShort(m.month)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Sum(
                soFar,
                label: 'by ${on(month, day, these.length)}',
                swatch: Container(width: 16, height: 4, color: tone),
                strong: true,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _Sum(
                then,
                label: 'by ${on(last, day, those.length)}',
                swatch: Container(width: 16, height: 2, color: c.inkFaint),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Semantics(
          label:
              '${Format.month(month.month)} against ${Format.month(last.month)}. '
              '${Format.inr(these.last)} by ${on(month, now.day, now.day)}, '
              '${Format.inr(those[math.min(now.day, those.length) - 1])} on the same day last '
              'month, ${Format.inr(those.last)} in the whole of ${Format.month(last.month)}.',
          excludeSemantics: true,
          child: SizedBox(
            height: 150,
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
                onTapUp: (_) => setState(() => _day = null),
                onTapCancel: () => setState(() => _day = null),
                onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, box.maxWidth),
                onHorizontalDragEnd: (_) => setState(() => _day = null),
                child: Reveal(
                  duration: const Duration(milliseconds: 1500),
                  builder: (context, t) => CustomPaint(
                    size: Size.infinite,
                    painter: _RacePainter(
                      these: these,
                      those: those,
                      t: t,
                      day: _day,
                      tone: tone,
                      c: c,
                      names: (Format.month(month.month), Format.month(last.month)),
                      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.amount, {required this.label, required this.swatch, this.strong = false});

  final int amount;
  final String label;

  /// The swatch that ties the figure to its line.
  final Widget swatch;
  final bool strong;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: RollingNumber(
          amount,
          prefix: '₹',
          duration: const Duration(milliseconds: 450),
          style: strong ? Type.figure(32).ink(context) : Type.figure(32, weight: 520).soft(context),
        ),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          swatch,
          const SizedBox(width: 7),
          Flexible(child: Text(label, style: Type.small.soft(context))),
        ],
      ),
    ],
  );
}

class _RacePainter extends CustomPainter {
  _RacePainter({
    required this.these,
    required this.those,
    required this.t,
    required this.day,
    required this.tone,
    required this.c,
    required this.names,
    required this.scaler,
  });

  final List<int> these, those;
  final double t;
  final int? day;
  final Color tone;
  final Palette c;
  final (String, String) names;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    const head = 16.0, foot = 22.0;
    final top = math.max(1, math.max(these.last, those.last));
    final base = size.height - foot, tall = base - head;
    final slot = size.width / 31;
    double x(int day) => (day - .5) * slot;
    double y(int sum) => base - sum / top * tall;

    canvas.drawLine(
      Offset(0, base + .5),
      Offset(size.width, base + .5),
      Paint()
        ..color = c.line
        ..strokeWidth = 1,
    );

    // Money comes in steps, so the lines are steps and not slopes.
    Path steps(List<int> sums) {
      final path = Path()..moveTo(x(1), base);
      for (final (i, sum) in sums.indexed) {
        path.lineTo(x(i + 1), i == 0 ? base : y(sums[i - 1]));
        path.lineTo(x(i + 1), y(sum));
      }
      return path;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final race = clamp01(t) * size.width;
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(-4, 0, race + 4, size.height))
      ..drawPath(
        steps(those),
        pen
          ..strokeWidth = 2
          ..color = c.inkFaint,
      );
    final line = steps(these);
    final area = Path.from(line)
      ..lineTo(x(these.length), base)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = tone.withValues(alpha: c.night ? .2 : .12))
      ..drawPath(
        line,
        pen
          ..strokeWidth = 3.5
          ..color = tone,
      )
      ..restore();

    final end = Offset(x(these.length), y(these.last));
    if (race >= end.dx) {
      canvas
        ..drawCircle(end, 7, Paint()..color = c.surface)
        ..drawCircle(end, 5, Paint()..color = tone);
    }

    for (final d in const [1, 10, 20, 30]) {
      _label(canvas, '$d', Offset(x(d), base + 5), c.inkSoft, size.width);
    }
    if (day case final day?) {
      final at = x(day);
      canvas.drawLine(
        Offset(at, head - 8),
        Offset(at, base),
        Paint()
          ..color = c.inkSoft
          ..strokeWidth = 1,
      );
      for (final (sums, color) in [(those, c.inkFaint), (these, tone)]) {
        if (day > sums.length) continue;
        final spot = Offset(at, y(sums[day - 1]));
        canvas
          ..drawCircle(spot, 7, Paint()..color = c.surface)
          ..drawCircle(spot, 5, Paint()..color = color);
      }
    } else if (t > .9) {
      // The whole of last month, named where its line ends.
      _label(
        canvas,
        '${names.$2} ${Format.inrShort(those.last)}',
        Offset(size.width, y(those.last) - 17),
        c.inkSoft.withValues(alpha: (t - .9) * 10),
        size.width,
        anchor: 1,
      );
    }
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at,
    Color color,
    double limit, {
    double anchor = .5,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: Type.caption.copyWith(color: color),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    p
      ..paint(
        canvas,
        Offset((at.dx - p.width * anchor).clamp(0, math.max<double>(0, limit - p.width)), at.dy),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_RacePainter old) =>
      old.t != t || old.day != day || old.c != c || old.these != these || old.those != those;
}
