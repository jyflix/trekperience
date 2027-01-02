import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/units.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/studio_draft.dart';
import '../../domain/domain.dart';
import 'studio_check.dart';
import 'studio_parts.dart';

/// The days, one under the other. One is open at a time, and the hill above
/// follows every number.
class WalkStep extends ConsumerWidget {
  const WalkStep({
    required this.draft,
    required this.change,
    required this.openDay,
    required this.onOpen,
    super.key,
  });

  final StudioDraft draft;
  final Change change;

  /// The key of the day that is being written.
  final int? openDay;
  final ValueChanged<int?> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gaps = gapsIn(draft).where((gap) => gap.step == StudioStep.walk);
    final high = draft.highest;
    final started = draft.totalKm > 0 && draft.route.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          draft.baseAltitudeM == null
              ? 'The hill above needs the height of the trailhead, on the first page.'
              : started
              ? '${Format.days(draft.days.length)}, ${Format.km(draft.totalKm)} on foot, '
                    'up to ${ref.altitude(high!.altitudeM)}.'
              : 'Fill in a day and the hill above takes its shape.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 14),
        for (final (i, day) in draft.days.indexed)
          _DayCard(
            key: ValueKey(day.key),
            draft: draft,
            index: i,
            open: openDay == day.key,
            gaps: [
              for (final gap in gaps)
                if (gap.day == day.key) gap,
            ],
            onTap: () => onOpen(openDay == day.key ? null : day.key),
            change: (next) => change(
              (d) => d.copyWith(
                days: [for (final other in d.days) other.key == day.key ? next(other) : other],
              ),
            ),
            onRemove: draft.days.length == 1
                ? null
                : () {
                    final at = i;
                    change(
                      (d) => d.copyWith(
                        days: [
                          for (final other in d.days)
                            if (other.key != day.key) other,
                        ],
                      ),
                    );
                    showToast(
                      context,
                      'Day ${i + 1} is gone.',
                      action: 'Undo',
                      onAction: undoing(
                        context,
                        (store) => store.read(studioDraftProvider.notifier).change((d) {
                          // A new one may have come in its place, with its key.
                          final isTaken = d.days.any((other) => other.key == day.key);
                          final back = isTaken ? day.copyWith(key: d.nextKey) : day;
                          return d.copyWith(
                            days: [...d.days]..insert(math.min(at, d.days.length), back),
                          );
                        }),
                      ),
                    );
                  },
          ),
        const SizedBox(height: 6),
        QuietButton(
          label: 'Add day ${draft.days.length + 1}',
          icon: Icons.add_rounded,
          expand: true,
          onPressed: () {
            final key = draft.nextKey;
            change(
              (d) => d.copyWith(
                days: [
                  ...d.days,
                  StudioDay(key: key),
                ],
              ),
            );
            onOpen(key);
          },
        ),
      ],
    );
  }
}

class _DayCard extends ConsumerWidget {
  const _DayCard({
    required this.draft,
    required this.index,
    required this.open,
    required this.gaps,
    required this.onTap,
    required this.change,
    required this.onRemove,
    super.key,
  });

  final StudioDraft draft;
  final int index;
  final bool open;
  final List<StudioGap> gaps;
  final VoidCallback onTap;
  final void Function(StudioDay Function(StudioDay day) next) change;
  final VoidCallback? onRemove;

  StudioDay get day => draft.days[index];

  String get _title {
    if (day.byRoad) {
      return draft.baseName.trim().isEmpty ? 'The drive in' : 'Drive to ${draft.baseName.trim()}';
    }
    final from = draft.startOf(index).place, to = day.place.trim();
    if (to.isEmpty) return from.isEmpty ? 'On foot' : 'From $from';
    return from.isEmpty || from == to ? to : '$from to $to';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final facts = [
      if (day.byRoad) 'By road' else if (day.km != null) Format.km(day.km!),
      if (day.hours case final hours?) Format.duration(Duration(minutes: (hours * 60).round())),
      if (day.altitudeM case final height? when !day.byRoad) 'ends at ${ref.altitude(height)}',
      if (day.top?.altitudeM case final top? when !day.byRoad) 'over ${ref.altitude(top)}',
    ];
    final done = gaps.isEmpty;
    return AnimatedContainer(
      duration: Motion.base,
      curve: Motion.ascend,
      margin: EdgeInsets.only(bottom: open ? 14 : 4),
      padding: EdgeInsets.symmetric(horizontal: open ? 16 : 0),
      decoration: BoxDecoration(
        color: open ? c.surface : c.surface.withValues(alpha: 0),
        borderRadius: Corners.cardAll,
      ),
      child: Grow(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Semantics(
                expanded: open,
                child: Pressable(
                  onTap: onTap,
                  depth: .012,
                  label:
                      'Day ${index + 1}. $_title. ${facts.isEmpty ? '' : '${facts.join(', ')}. '}'
                      '${done ? 'Complete' : 'Not complete'}',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        RoadStone(
                          cap: Role.organiser.cap,
                          width: 38,
                          height: 48,
                          unpainted: !done,
                          seed: index * 3 + 1,
                          child: Text(
                            '${index + 1}',
                            textScaler: TextScaler.noScaling,
                            style: Type.figure(17)
                                .copyWith(color: done ? StonePaint.ink : c.inkSoft),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_title, style: Type.bodyStrong.ink(context)),
                              Text(
                                facts.isEmpty ? 'Not written yet' : facts.join(', '),
                                style: Type.small.soft(context),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedRotation(
                          turns: open ? .5 : 0,
                          duration: Motion.base,
                          child: Icon(Icons.expand_more_rounded, color: c.inkFaint, size: 24),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (open) _form(context),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final top = day.top;
    void climbs(bool on) => change((d) => d.copyWith(top: () => on ? const StudioTop() : null));
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segments<bool>(
            options: const {false: 'On foot', true: 'By road'},
            value: day.byRoad,
            onChanged: (byRoad) => change((d) => d.copyWith(byRoad: byRoad)),
          ),
          const SizedBox(height: 16),
          if (day.byRoad)
            NumberEntry(
              label: 'Hours on the road',
              unit: 'h',
              decimals: true,
              initial: day.hours,
              onChanged: (v) => change((d) => d.copyWith(hours: () => v)),
            )
          else ...[
            Entry(
              label: 'Where the day ends',
              initial: day.place,
              onChanged: (v) => change((d) => d.copyWith(place: v)),
            ),
            const SizedBox(height: 16),
            Pair(
              NumberEntry(
                label: 'Distance',
                unit: 'km',
                decimals: true,
                initial: day.km,
                onChanged: (v) => change((d) => d.copyWith(km: () => v)),
              ),
              NumberEntry(
                label: 'Hours on foot',
                unit: 'h',
                decimals: true,
                initial: day.hours,
                onChanged: (v) => change((d) => d.copyWith(hours: () => v)),
              ),
            ),
            const SizedBox(height: 16),
            NumberEntry(
              label: 'Height where the day ends',
              unit: 'm',
              initial: day.altitudeM,
              onChanged: (v) => change((d) => d.copyWith(altitudeM: () => v?.round())),
            ),
            const SizedBox(height: 8),
            MergeSemantics(
              child: TrailRow(
                title: 'Over a higher point',
                detail: 'A summit, a pass or a lake on the way',
                trailing: Switch(value: top != null, onChanged: climbs),
                onTap: () => climbs(top == null),
              ),
            ),
            if (top != null) ..._top(top),
          ],
          const SizedBox(height: 12),
          Entry(
            label: 'What to know about this day',
            help: 'Water, shelter, where to turn back.',
            initial: day.note,
            lines: 2,
            onChanged: (v) => change((d) => d.copyWith(note: v)),
          ),
          if (gaps.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final gap in gaps) GapLine(gap.words),
          ],
          if (onRemove != null) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: QuietButton(
                label: 'Remove day ${index + 1}',
                icon: Icons.remove_circle_outline_rounded,
                onPressed: onRemove,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static const _tops = {
    WaypointKind.summit: 'Summit',
    WaypointKind.pass: 'Pass',
    WaypointKind.lake: 'Lake',
    WaypointKind.viewpoint: 'Ridge or view',
    WaypointKind.meadow: 'Meadow',
    WaypointKind.fort: 'Fort',
  };

  List<Widget> _top(StudioTop top) {
    void set(StudioTop Function(StudioTop top) next) =>
        change((d) => d.copyWith(top: () => next(d.top ?? const StudioTop())));
    return [
      const SizedBox(height: 6),
      Chips<WaypointKind>(
        options: {..._tops.keys, top.kind},
        label: (kind) => _tops[kind] ?? 'Something else',
        isPicked: (kind) => kind == top.kind,
        onTap: (kind) => set((t) => t.copyWith(kind: kind)),
      ),
      const SizedBox(height: 16),
      Pair(
        Entry(
          label: 'Its name',
          initial: top.name,
          onChanged: (v) => set((t) => t.copyWith(name: v)),
        ),
        NumberEntry(
          label: 'Its height',
          unit: 'm',
          initial: top.altitudeM,
          onChanged: (v) => set((t) => t.copyWith(altitudeM: () => v?.round())),
        ),
      ),
    ];
  }
}
