import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';

/// Days someone has already given away, drawn into the calendar so that a
/// clash is seen before it happens.
typedef BusyDays = ({DateTime start, DateTime end, String why});

/// Where the days of a month stand in weeks that start on Monday.
@immutable
class MonthGrid {
  const MonthGrid(this.month);

  /// Its first day.
  final DateTime month;

  int get _lead => month.weekday - 1;

  int get days => DateTime(month.year, month.month + 1, 0).day;

  int get weeks => ((_lead + days) / 7).ceil();

  bool holds(DateTime day) => day.year == month.year && day.month == month.month;

  /// Counted from the top left, 0 for a Monday in the first week. Days of
  /// other months get what they would have if the weeks went on.
  int indexOf(DateTime day) => _lead + month.daysUntil(day);

  /// The day under a finger, [x] and [y] in cells. Null outside the month.
  DateTime? dayAt(double x, double y) {
    final day = y.floor() * 7 + x.floor().clamp(0, 6) - _lead + 1;
    return day < 1 || day > days ? null : DateTime(month.year, month.month, day);
  }
}

/// The bands, the busy days and the numbers of one month.
class MonthPainter extends CustomPainter {
  MonthPainter({
    required this.grid,
    required this.cell,
    required this.batches,
    required this.picked,
    required this.before,
    required this.run,
    required this.busy,
    required this.today,
    required this.c,
    required this.scaler,
  }) : super(repaint: run);

  final MonthGrid grid;
  final double cell;
  final List<({Batch batch, bool full})> batches;
  final Batch? picked;
  final Batch? before;
  final Animation<double> run;
  final List<BusyDays> busy;
  final DateTime today;
  final Palette c;
  final TextScaler scaler;

  /// Bands of a batch, one for each week it touches. [share] of it is drawn,
  /// from its first day on.
  Path _bands(DateTime start, DateTime end, double wide, {double share = 1, double inset = 3}) {
    final path = Path();
    final first = grid.indexOf(start), last = grid.indexOf(end);
    final until = first + (last - first + 1) * share;
    for (var row = math.max(0, first ~/ 7); row < grid.weeks && row * 7 <= last; row++) {
      final from = math.max(first, row * 7), to = math.min(until, (row + 1) * 7.0);
      if (from >= to) break;
      final opens = from == first, closes = to >= last + 1 || to < (row + 1) * 7;
      path.addRRect(
        RRect.fromLTRBAndCorners(
          from % 7 * wide + (opens ? 2 : -2),
          row * cell + inset,
          (to - row * 7) * wide - (closes ? 2 : -2),
          (row + 1) * cell - inset,
          topLeft: Radius.circular(opens ? 10 : 0),
          bottomLeft: Radius.circular(opens ? 10 : 0),
          topRight: Radius.circular(closes ? 10 : 0),
          bottomRight: Radius.circular(closes ? 10 : 0),
        ),
      );
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width / 7, t = Curves.easeInOutCubic.transform(run.value);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);

    for (final (:batch, :full) in batches) {
      canvas.drawPath(
        _bands(batch.start, batch.end, wide),
        full
            ? (Paint()
                ..color = c.line
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.4)
            : (Paint()..color = c.night ? c.surface : Color.lerp(c.sunken, c.line, .45)!),
      );
    }
    if (before case final before? when t < 1 && before.id != picked?.id) {
      canvas.drawPath(
        _bands(before.start, before.end, wide),
        Paint()..color = c.sun.withValues(alpha: 1 - t),
      );
    }
    final sunny = switch (picked) {
      final picked? when t > 0 => _bands(picked.start, picked.end, wide, share: t),
      _ => null,
    };
    if (sunny != null) canvas.drawPath(sunny, Paint()..color = c.sun);

    final mark = Paint()
      ..color = c.info
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final days in busy) {
      for (var day = days.start; !day.isAfter(days.end); day = day.plusDays(1)) {
        if (!grid.holds(day)) continue;
        final i = grid.indexOf(day);
        final x = (i % 7 + .5) * wide, y = (i ~/ 7 + 1) * cell - 7;
        canvas.drawLine(Offset(x - 5, y), Offset(x + 5, y), mark);
      }
    }

    _numbers(canvas, wide, onSun: false);
    if (sunny != null) {
      canvas.clipPath(sunny);
      _numbers(canvas, wide, onSun: true);
    }
    canvas.restore();
  }

  void _numbers(Canvas canvas, double wide, {required bool onSun}) {
    final going = {
      for (final (:batch, :full) in batches)
        for (var i = 0; i < batch.days; i++)
          if (!full) batch.start.plusDays(i),
    };
    for (var day = 1; day <= grid.days; day++) {
      final date = DateTime(grid.month.year, grid.month.month, day);
      if (onSun && picked?.dayNumberOn(date) == null) continue;
      final i = grid.indexOf(date);
      final center = Offset((i % 7 + .5) * wide, (i ~/ 7 + .5) * cell);
      final isToday = date.isSameDay(today), open = going.contains(date);
      final text = TextPainter(
        text: TextSpan(
          text: '$day',
          style: (open || onSun ? Type.smallStrong : Type.small).copyWith(
            color: onSun ? c.onSun : (open ? c.ink : c.inkFaint),
            decoration: isToday ? TextDecoration.underline : null,
            decorationColor: c.ink,
            decorationThickness: 2,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      text
        ..paint(canvas, center - Offset(text.width / 2, text.height / 2))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(MonthPainter old) =>
      old.grid.month != grid.month ||
      old.cell != cell ||
      old.picked?.id != picked?.id ||
      old.before?.id != before?.id ||
      old.c != c ||
      old.scaler != scaler ||
      old.today != today ||
      !listEquals(old.batches, batches) ||
      !listEquals(old.busy, busy);
}
