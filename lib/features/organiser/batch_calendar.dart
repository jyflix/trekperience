import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'batch_draft.dart';
import 'brush_stroke.dart';

/// The coming year of a trek, month by month on one painted strip. A milestone
/// stands on the month that is open below.
class MonthRail extends StatefulWidget {
  const MonthRail({
    required this.trek,
    required this.first,
    required this.shown,
    required this.onPick,
    super.key,
  });

  final Trek trek;

  /// The first month anything could start in.
  final DateTime first;
  final DateTime shown;
  final ValueChanged<DateTime> onPick;

  /// How many months can be planned.
  static const months = 15;

  @override
  State<MonthRail> createState() => _MonthRailState();
}

class _MonthRailState extends State<MonthRail> {
  static const _cell = 58.0, _tall = 56.0;

  late final _scroll = ScrollController(initialScrollOffset: _restFor(_index));

  int get _index =>
      (widget.shown.year - widget.first.year) * 12 + widget.shown.month - widget.first.month;

  /// Leaves a month in sight on either side of the chosen one.
  double _restFor(int index) => math.max(0, (index - 1.5) * _cell);

  @override
  void didUpdateWidget(MonthRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown == widget.shown || !_scroll.hasClients) return;
    final left = _index * _cell, seen = _scroll.offset;
    final wide = _scroll.position.viewportDimension;
    if (left - _cell * .5 >= seen && left + _cell * 1.5 <= seen + wide) return;
    final to = _restFor(_index).clamp(0.0, _scroll.position.maxScrollExtent);
    Motion.reduced(context)
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: Motion.settle, curve: Motion.ascend);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: Space.page,
        child: SizedBox(
          width: MonthRail.months * _cell,
          height: _tall + 10,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 10,
                child: CustomPaint(
                  painter: _RailPainter(
                    kinds: [
                      for (var i = 0; i < MonthRail.months; i++)
                        MonthKind.of(
                          widget.trek,
                          DateTime(widget.first.year, widget.first.month + i).month,
                        ),
                    ],
                    c: c,
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
                curve: Motion.ascend,
                left: _index * _cell + 3,
                top: 0,
                width: _cell - 6,
                height: _tall,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: Role.organiser.cap,
                    shape: const StoneBorder(foot: 4),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < MonthRail.months; i++)
                    _month(context, DateTime(widget.first.year, widget.first.month + i), i),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _month(BuildContext context, DateTime month, int i) {
    final c = context.palette;
    final picked = i == _index;
    final kind = MonthKind.of(widget.trek, month.month);
    final color = picked
        ? Role.organiser.onCap
        : kind == MonthKind.shut
        ? c.inkFaint
        : c.ink;
    return Pressable(
      onTap: () {
        Haptics.tick();
        widget.onPick(month);
      },
      depth: .06,
      selected: picked,
      label:
          '${Format.month(month.month)} ${month.year}, ${switch (kind) {
            MonthKind.good => 'a good month',
            MonthKind.between => 'outside the best months',
            MonthKind.shut => 'closed or unsafe',
          }}',
      child: SizedBox(
        width: _cell,
        height: _tall + 10,
        child: Padding(
          // Clear of the shoulders of the stone.
          padding: const EdgeInsets.only(top: 20, bottom: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedDefaultTextStyle(
                duration: Motion.quick,
                style: Type.smallStrong.copyWith(color: color, height: 1.15),
                child: Text(Format.monthShort(month.month)),
              ),
              if (kind == MonthKind.shut)
                Icon(Icons.lock_outline_rounded, size: 12, color: color)
              else if (month.month == 1)
                Text('${month.year}', style: Type.caption.copyWith(color: color, height: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({required this.kinds, required this.c});

  final List<MonthKind> kinds;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)));
    final wide = size.width / kinds.length;
    for (final (i, kind) in kinds.indexed) {
      final band = Rect.fromLTWH(i * wide, 0, wide - 1.5, size.height);
      canvas.drawRect(band, Paint()..color = kind == MonthKind.good ? c.sun : c.sunken);
      if (kind == MonthKind.shut) paintHatch(canvas, band, c);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.c != c || !_same(old.kinds, kinds);

  static bool _same(List<MonthKind> a, List<MonthKind> b) =>
      a.length == b.length && a.indexed.every((entry) => b[entry.$1] == entry.$2);
}

/// Slanted lines over a stretch nobody should go in.
void paintHatch(Canvas canvas, Rect area, Palette c, {double gap = 6}) {
  final pen = Paint()
    ..color = c.inkFaint.withValues(alpha: c.night ? .5 : .55)
    ..strokeWidth = 1.2;
  canvas
    ..save()
    ..clipRect(area);
  for (var x = area.left - area.height; x < area.right; x += gap) {
    canvas.drawLine(Offset(x, area.bottom), Offset(x + area.height, area.top), pen);
  }
  canvas.restore();
}

/// One month of days. The days of the batch are brushed on in a single stroke
/// that runs on over the end of a week.
class DaysGrid extends StatefulWidget {
  const DaysGrid({
    required this.trek,
    required this.month,
    required this.today,
    required this.start,
    required this.days,
    required this.taken,
    required this.onPick,
    required this.onTurn,
    this.keep,
    super.key,
  });

  final Trek trek;
  final DateTime month;
  final DateTime today;
  final DateTime? start;
  final int days;

  /// Other dates already open on this trek.
  final List<Batch> taken;

  /// The date the batch has now, which may stay whatever day it is.
  final DateTime? keep;
  final ValueChanged<DateTime> onPick;

  /// A swipe to the next month (1) or the one before (-1).
  final ValueChanged<int> onTurn;

  @override
  State<DaysGrid> createState() => _DaysGridState();
}

class _DaysGridState extends State<DaysGrid> with SingleTickerProviderStateMixin {
  late final _brush = AnimationController(vsync: this, duration: _timeFor(widget.days))..value = 1;
  late final _stroke = CurvedAnimation(parent: _brush, curve: Motion.cross);

  static Duration _timeFor(int days) => Duration(milliseconds: 260 + math.min(days, 10) * 60);

  @override
  void didUpdateWidget(DaysGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.start != widget.start || oldWidget.days != widget.days) {
      _brush.duration = _timeFor(widget.days);
      final more = oldWidget.start == widget.start && widget.days > oldWidget.days;
      Motion.reduced(context)
          ? _brush.value = 1
          : _brush.forward(from: more ? oldWidget.days / widget.days : 0);
    }
  }

  @override
  void dispose() {
    _stroke.dispose();
    _brush.dispose();
    super.dispose();
  }

  DateTime get _first => DateTime(widget.month.year, widget.month.month);

  /// Empty places before the first of the month.
  int get _lead => _first.weekday - 1;

  int get _weeks => ((_lead + DateTime(_first.year, _first.month + 1, 0).day) / 7).ceil();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final kind = MonthKind.of(widget.trek, widget.month.month);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: GestureDetector(
        onHorizontalDragEnd: (drag) {
          final speed = drag.primaryVelocity ?? 0;
          if (speed.abs() > 200) widget.onTurn(speed < 0 ? 1 : -1);
        },
        child: Column(
          children: [
            Row(
              children: [
                for (final day in const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'])
                  Expanded(
                    child: Text(
                      day,
                      textAlign: TextAlign.center,
                      style: Type.caption.soft(context),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            CustomPaint(
              painter: _DaysPainter(
                stroke: _stroke,
                from: widget.start == null ? null : _lead + _first.daysUntil(widget.start!),
                days: widget.days,
                weeks: _weeks,
                hatched: kind == MonthKind.shut,
                seed: widget.start?.day ?? 1,
                c: c,
              ),
              child: Column(
                children: [
                  for (var week = 0; week < _weeks; week++)
                    Row(
                      children: [
                        for (var place = week * 7; place < week * 7 + 7; place++)
                          Expanded(child: _day(context, place, kind)),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _day(BuildContext context, int place, MonthKind kind) {
    final day = _first.plusDays(place - _lead);
    final inMonth = day.month == _first.month;
    if (place < _lead) return const SizedBox(height: DaysGridMetrics.tall);
    final c = context.palette;
    final start = widget.start;
    final into = start == null ? -1 : start.daysUntil(day);
    final covered = into >= 0 && into < widget.days;
    final keeps = widget.keep?.isSameDay(day) ?? false;
    final may = inMonth && (keeps || kind != MonthKind.shut && widget.today.daysUntil(day) >= 1);
    final others = widget.taken.any((batch) => batch.dayNumberOn(day) != null);
    final number = AnimatedBuilder(
      animation: _stroke,
      builder: (context, _) {
        final wet = covered ? clamp01(_stroke.value * widget.days - into + .5) : 0.0;
        final dry = may ? c.ink : c.inkFaint.withValues(alpha: inMonth ? 1 : .7);
        return Text(
          '${day.day}',
          style: Type.figure(
            17,
            weight: covered || may ? 620 : 480,
          ).copyWith(color: Color.lerp(dry, Role.organiser.onCap, wet)),
        );
      },
    );
    return Pressable(
      onTap: may
          ? () {
              Haptics.tap();
              widget.onPick(day);
            }
          : null,
      depth: .1,
      selected: covered,
      label:
          '${Format.day(day)}'
          '${others ? ', you have a batch then' : ''}',
      child: SizedBox(
        height: DaysGridMetrics.tall,
        child: Stack(
          alignment: Alignment.center,
          children: [
            number,
            if (day.isSameDay(widget.today))
              Positioned(
                bottom: 5,
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(color: c.sunInk, shape: BoxShape.circle),
                ),
              ),
            if (others && !covered)
              Positioned(
                left: 0,
                right: 0,
                bottom: 6,
                height: 3,
                child: ColoredBox(color: Role.organiser.cap.withValues(alpha: .55)),
              ),
          ],
        ),
      ),
    );
  }
}

abstract final class DaysGridMetrics {
  static const tall = 46.0;
}

class _DaysPainter extends CustomPainter {
  _DaysPainter({
    required this.stroke,
    required this.from,
    required this.days,
    required this.weeks,
    required this.hatched,
    required this.seed,
    required this.c,
  }) : super(repaint: stroke);

  final Animation<double> stroke;

  /// The place in the grid the batch starts on. Can lie before or after it.
  final int? from;
  final int days, weeks, seed;
  final bool hatched;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)));
    if (hatched) {
      canvas.drawRect(Offset.zero & size, Paint()..color = c.sunken.withValues(alpha: .6));
      paintHatch(canvas, Offset.zero & size, c, gap: 12);
    }
    final from = this.from;
    if (from == null) return;
    final wide = size.width / 7;
    final done = stroke.value * days;
    for (var week = 0; week < weeks; week++) {
      final a = math.max(from, week * 7), b = math.min(from + days, week * 7 + 7);
      if (a >= b) continue;
      final top = week * DaysGridMetrics.tall;
      paintBrushStroke(
        canvas,
        Rect.fromLTRB(
          (a - week * 7) * wide + (a == from ? 3 : 0),
          top + 5,
          (b - week * 7) * wide - (b == from + days ? 3 : 0),
          top + DaysGridMetrics.tall - 5,
        ),
        color: Role.organiser.cap,
        seed: seed + week,
        to: clamp01((done - (a - from)) / (b - a)),
        openStart: a != from,
        openEnd: b != from + days,
      );
    }
  }

  @override
  bool shouldRepaint(_DaysPainter old) =>
      old.from != from ||
      old.days != days ||
      old.weeks != weeks ||
      old.hatched != hatched ||
      old.c != c;
}
