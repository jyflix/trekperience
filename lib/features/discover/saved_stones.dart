import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/stone_badge.dart';
import '../../common/trek_stone.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart' show Tone;
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'saved_ground.dart';
import 'trek_status.dart';

/// Saved treks standing in rows. The chosen ones step forward and the rest
/// back; one that is let go sinks into the ground, and the others close up.
class SavedStones extends StatefulWidget {
  const SavedStones({
    required this.treks,
    required this.month,
    required this.picked,
    required this.onPick,
    required this.onHold,
    required this.onRemove,
    required this.onFindMore,
    super.key,
  });

  /// In the order they stand.
  final List<Trek> treks;
  final int month;

  /// The ids chosen so far, or null while nobody is choosing.
  final List<String>? picked;
  final ValueChanged<Trek> onPick, onHold, onRemove;
  final VoidCallback onFindMore;

  @override
  State<SavedStones> createState() => _SavedStonesState();
}

class _SavedStonesState extends State<SavedStones> {
  /// Those on their way down, with the place they stood in.
  final _leaving = <String, ({Trek trek, int place})>{};

  /// Who was here when the page opened. Anyone else comes up out of the ground.
  late final Set<String> _first = {for (final trek in widget.treks) trek.id};

  static const _gap = 14.0, _between = 36.0;

  @override
  void didUpdateWidget(SavedStones old) {
    super.didUpdateWidget(old);
    final now = {for (final trek in widget.treks) trek.id};
    for (final (i, trek) in old.treks.indexed) {
      if (now.contains(trek.id)) continue;
      _first.remove(trek.id);
      if (!Motion.reduced(context)) _leaving[trek.id] = (trek: trek, place: i);
    }
    _leaving.removeWhere((id, _) => now.contains(id));
  }

  /// 1 in front, -1 behind, 0 in the row.
  double _step(Trek trek) {
    final picked = widget.picked;
    if (picked == null) return 0;
    if (picked.contains(trek.id)) return 1;
    return picked.length == 2 ? -1 : -.4;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final across = box.maxWidth > 560 ? 3 : 2;
      final width = (box.maxWidth - _gap * (across - 1)) / across;
      final height = width * 1.5, row = height + _between;
      // An odd one out gets a stone beside it that nobody has painted yet.
      final gap = widget.treks.length % across;
      final slots = widget.treks.length + (gap == 0 ? 0 : 1);
      final rows = (slots / across).ceil();
      final walk = Motion.reduced(context) ? Duration.zero : Motion.settle;
      Widget at(int place, {required Key key, required Widget child}) => AnimatedPositioned(
        key: key,
        duration: walk,
        curve: Motion.cross,
        left: (place % across) * (width + _gap),
        top: (place ~/ across) * row,
        width: width,
        height: height,
        child: child,
      );
      Widget stone(Trek trek, int place, {bool leaving = false}) => at(
        place,
        key: ValueKey(trek.id),
        child: _Standing(
          trek: trek,
          month: widget.month,
          size: Size(width, height),
          step: _step(trek),
          order: place,
          rises: !_first.contains(trek.id),
          leaving: leaving,
          onGone: () {
            if (mounted) setState(() => _leaving.remove(trek.id));
          },
          number: switch (widget.picked?.indexOf(trek.id)) {
            null || -1 => null,
            final i => i + 1,
          },
          choosing: widget.picked != null,
          onPick: () => widget.onPick(trek),
          onHold: () => widget.onHold(trek),
          onRemove: () => widget.onRemove(trek),
        ),
      );
      final standing = [for (final (i, trek) in widget.treks.indexed) (trek: trek, place: i)]
        // Whoever stands in front is drawn last.
        ..sort((x, y) => _step(x.trek).compareTo(_step(y.trek)));
      return AnimatedContainer(
        duration: walk,
        curve: Motion.cross,
        height: rows * row,
        child: CustomPaint(
          painter: RowsPainter(rows: rows, row: row, foot: height, c: context.palette),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (gap != 0)
                at(
                  widget.treks.length,
                  key: const ValueKey('next'),
                  child: NextStone(faded: widget.picked != null, onTap: widget.onFindMore),
                ),
              for (final (:trek, :place) in _leaving.values) stone(trek, place, leaving: true),
              for (final (:trek, :place) in standing) stone(trek, place),
            ],
          ),
        ),
      );
    },
  );
}

/// One stone in its row, and the round button on its shoulder.
class _Standing extends ConsumerStatefulWidget {
  const _Standing({
    required this.trek,
    required this.month,
    required this.size,
    required this.step,
    required this.order,
    required this.rises,
    required this.leaving,
    required this.onGone,
    required this.number,
    required this.choosing,
    required this.onPick,
    required this.onHold,
    required this.onRemove,
  });

  final Trek trek;
  final int month;
  final Size size;
  final double step;
  final int order;
  final bool rises, leaving, choosing;
  final VoidCallback onGone, onPick, onHold, onRemove;

  /// 1 or 2 once chosen.
  final int? number;

  @override
  ConsumerState<_Standing> createState() => _StandingState();
}

class _StandingState extends ConsumerState<_Standing> with TickerProviderStateMixin {
  late final _up = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 360),
    value: widget.rises ? 0 : 1,
  );
  late final _step = AnimationController.unbounded(vsync: this, value: widget.step);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.leaving || _up.value == 1) return;
    Motion.reduced(context) ? _up.value = 1 : _up.forward();
  }

  @override
  void didUpdateWidget(_Standing old) {
    super.didUpdateWidget(old);
    if (widget.leaving && !old.leaving) {
      _up.reverse().whenComplete(widget.onGone);
    } else if (!widget.leaving && old.leaving) {
      _up.forward();
    }
    if (widget.step != old.step) {
      if (Motion.reduced(context)) {
        _step.value = widget.step;
      } else {
        _step.animateWith(SpringSimulation(Motion.give, _step.value, widget.step, _step.velocity));
      }
    }
  }

  @override
  void dispose() {
    _up.dispose();
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final note = savedNote(
      trek,
      month: widget.month,
      dates: ref.watch(openDatesProvider(trek.id)),
      going: ref.watch(goingProvider(trek.id)),
    );
    final Size(:width, :height) = widget.size;
    final body = Shouldered(
      badge: _Shoulder(
        name: trek.name,
        choosing: widget.choosing,
        number: widget.number,
        onTap: widget.choosing ? widget.onPick : widget.onRemove,
      ),
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPress: widget.choosing ? null : widget.onHold,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: TrekStone(
            trek: trek,
            width: width,
            height: height,
            alive: false,
            note: note.text,
            noteTone: note.tone,
            onTap: widget.choosing ? widget.onPick : null,
            canSave: false,
          ),
        ),
      ),
    );
    return IgnorePointer(
      ignoring: widget.leaving,
      child: AnimatedBuilder(
        animation: Listenable.merge([_up, _step]),
        builder: (context, child) {
          final s = _step.value;
          final up = widget.leaving
              ? Curves.easeIn.transform(_up.value)
              : Motion.ascend.transform(_up.value);
          // Nearer is larger and lower, as it is on a real slope.
          final scale = s > 0 ? lerp(1, 1.075, s) : lerp(1, .9, -s);
          final drop = s > 0 ? 15 * s : 7 * s;
          Widget moved = Transform.translate(
            offset: Offset(0, drop),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.bottomCenter,
              child: Opacity(opacity: (1 + s * .5).clamp(.5, 1), child: child),
            ),
          );
          if (up < 1) {
            moved = ClipRect(
              clipper: const _AboveGround(),
              child: Transform.translate(offset: Offset(0, (1 - up) * height), child: moved),
            );
          }
          return moved;
        },
        child: widget.rises ? body : Ascend(order: widget.order, child: body),
      ),
    );
  }
}

/// What to say on a saved stone. Someone who kept a trek for later wants its
/// next date, even when that is months away.
TrekNote savedNote(
  Trek trek, {
  required int month,
  required List<OpenDate> dates,
  required DateTime? going,
}) {
  final note = trekNote(trek, month: month, dates: dates, going: going);
  if (shutNote(trek) != null || going != null || dates.isEmpty || trek.isInSeason(month)) {
    return note;
  }
  final next = dates.first;
  final day = shortDay(next.batch.start);
  return next.seats <= fewSeats
      ? (text: '${Format.plural(next.seats, 'seat')}, $day', tone: Tone.warn)
      : (text: 'Next $day', tone: Tone.plain);
}

class _AboveGround extends CustomClipper<Rect> {
  const _AboveGround();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-20, -20, size.width + 20, size.height + 1);

  @override
  bool shouldReclip(_AboveGround old) => false;
}

/// A heart that lets the trek go. While choosing it becomes an empty ring, and
/// a number once the stone is chosen.
class _Shoulder extends StatelessWidget {
  const _Shoulder({
    required this.name,
    required this.choosing,
    required this.number,
    required this.onTap,
  });

  final String name;
  final bool choosing;
  final int? number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final number = this.number;
    return StoneBadge(
      onTap: onTap,
      selected: choosing ? number != null : null,
      label: choosing ? 'Choose $name' : 'Remove $name from saved',
      fill: number == null ? null : c.sun,
      line: number != null
          ? c.onSun
          : choosing
          ? c.inkFaint
          : null,
      weight: choosing ? 2 : 1,
      child: AnimatedSwitcher(
        duration: Motion.quick,
        transitionBuilder: (child, t) => ScaleTransition(scale: t, child: child),
        child: switch ((choosing, number)) {
          (false, _) => Icon(
            Icons.favorite_rounded,
            key: const ValueKey('heart'),
            size: 19,
            color: c.ink,
          ),
          (true, null) => const SizedBox.shrink(key: ValueKey('ring')),
          (true, final number) => Text(
            '$number',
            key: ValueKey(number),
            textScaler: TextScaler.noScaling,
            style: Type.figure(20).copyWith(color: c.onSun),
          ),
        },
      ),
    );
  }
}
