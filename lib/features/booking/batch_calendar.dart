import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../domain/domain.dart';
import 'month_painter.dart';

/// A month at a time, with each batch as a band over its days. Weeks start on
/// Monday, so that a weekend trek is one band and not two.
///
/// Tapping a band picks it. The sun then runs over its days, first to last.
class BatchCalendar extends StatefulWidget {
  const BatchCalendar({
    required this.batches,
    required this.picked,
    required this.isFull,
    required this.busy,
    required this.today,
    required this.onPick,
    super.key,
  });

  /// Soonest first, and at least one.
  final List<Batch> batches;
  final Batch? picked;
  final bool Function(Batch batch) isFull;
  final List<BusyDays> busy;
  final DateTime today;
  final ValueChanged<Batch> onPick;

  @override
  State<BatchCalendar> createState() => _BatchCalendarState();
}

class _BatchCalendarState extends State<BatchCalendar> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
    value: 1,
  );
  late DateTime _month = _monthOf((widget.picked ?? widget.batches.first).start);
  Batch? _before;
  bool _later = true;

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  DateTime get _first => _monthOf(widget.batches.first.start);
  DateTime get _last => _monthOf(widget.batches.last.start);

  @override
  void didUpdateWidget(BatchCalendar old) {
    super.didUpdateWidget(old);
    final picked = widget.picked;
    if (old.picked?.id == picked?.id || picked == null) return;
    _before = old.picked;
    _show(_monthOf(picked.start));
    Motion.reduced(context) ? _run.value = 1 : _run.forward(from: 0);
  }

  void _show(DateTime month) {
    if (month == _month) return;
    _later = month.isAfter(_month);
    _month = month;
  }

  /// To the next month that way with a departure in it.
  void _turn(int by) {
    DateTime? goal;
    for (final batch in widget.batches) {
      final month = _monthOf(batch.start);
      if (by > 0 && month.isAfter(_month)) {
        goal = month;
        break;
      }
      if (by < 0 && month.isBefore(_month)) goal = month;
    }
    if (goal == null) return;
    Haptics.tick();
    setState(() => _show(goal!));
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final still = Motion.reduced(context);
    final end = DateTime(_month.year, _month.month + 1, 0);
    final busyHere = [
      for (final days in widget.busy)
        if (!days.end.isBefore(_month) && !days.start.isAfter(end)) days,
    ];
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_month),
                  style: Type.heading.ink(context),
                ),
              ),
              _Arrow(
                icon: Icons.chevron_left_rounded,
                label: 'Earlier dates',
                onPressed: _month.isAfter(_first) ? () => _turn(-1) : null,
              ),
              _Arrow(
                icon: Icons.chevron_right_rounded,
                label: 'Later dates',
                onPressed: _month.isBefore(_last) ? () => _turn(1) : null,
              ),
            ],
          ),
          // The list under it says the same in words.
          ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragEnd: (d) {
                final speed = d.primaryVelocity ?? 0;
                if (speed.abs() > 120) _turn(speed < 0 ? 1 : -1);
              },
              child: Grow(
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: still ? Motion.quick : Motion.settle,
                    switchInCurve: Motion.ascend,
                    switchOutCurve: Motion.ascend,
                    layoutBuilder: (now, before) => Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        for (final old in before) Positioned(left: 0, right: 0, top: 0, child: old),
                        ?now,
                      ],
                    ),
                    transitionBuilder: (child, animation) {
                      if (still) return FadeTransition(opacity: animation, child: child);
                      final coming = child.key == ValueKey(_month);
                      final side = (coming ? 1.0 : -1.0) * (_later ? 1 : -1);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(
                            begin: Offset(side * .5, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: _Month(
                      key: ValueKey(_month),
                      month: _month,
                      batches: widget.batches,
                      picked: widget.picked,
                      before: _before,
                      run: _run,
                      isFull: widget.isFull,
                      busy: busyHere,
                      today: widget.today,
                      onPick: widget.onPick,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (busyHere.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                for (final why in {for (final days in busyHere) days.why})
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 18,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: c.info,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: Text(why, style: Type.small.soft(context))),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: Motion.base,
    opacity: onPressed == null ? .35 : 1,
    child: Padding(
      padding: const EdgeInsets.only(left: 8),
      child: RoundAction(icon: icon, label: label, onPressed: onPressed),
    ),
  );
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.batches,
    required this.picked,
    required this.before,
    required this.run,
    required this.isFull,
    required this.busy,
    required this.today,
    required this.onPick,
    super.key,
  });

  final DateTime month;
  final List<Batch> batches;
  final Batch? picked;
  final Batch? before;
  final Animation<double> run;
  final bool Function(Batch batch) isFull;
  final List<BusyDays> busy;
  final DateTime today;
  final ValueChanged<Batch> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final grid = MonthGrid(month);
    final scaler = MediaQuery.textScalerOf(context);
    final cell = math.max(36.0, scaler.scale(13.5) * 1.35 + 15);
    return Column(
      children: [
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, letter) in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'].indexed)
              Expanded(
                child: Text(
                  letter,
                  textAlign: TextAlign.center,
                  style: i > 4 ? Type.caption.ink(context) : Type.caption.faint(context),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final day = grid.dayAt(
                d.localPosition.dx / (box.maxWidth / 7),
                d.localPosition.dy / cell,
              );
              final batch = batches.where((b) => day != null && b.dayNumberOn(day) != null);
              if (batch.isNotEmpty) onPick(batch.first);
            },
            child: CustomPaint(
              size: Size(box.maxWidth, cell * grid.weeks),
              painter: MonthPainter(
                grid: grid,
                cell: cell,
                batches: [
                  for (final batch in batches)
                    if (grid.holds(batch.start) || grid.holds(batch.end))
                      (batch: batch, full: isFull(batch)),
                ],
                picked: picked,
                before: before,
                run: run,
                busy: busy,
                today: today,
                c: c,
                scaler: scaler,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
