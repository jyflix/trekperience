import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'trek_filter.dart';
import 'way_out.dart' show heightWords;

/// Every filter on one sheet. The button at the bottom stays in sight and
/// counts along, so nobody has to guess how much is left.
Future<TrekQuery?> askFilters(
  BuildContext context, {
  required TrekQuery query,
  required int thisMonth,
  required int Function(TrekQuery query) countOf,
}) => showModalBottomSheet<TrekQuery>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  sheetAnimationStyle: const AnimationStyle(
    duration: Duration(milliseconds: 420),
    reverseDuration: Duration(milliseconds: 240),
    curve: Motion.ascend,
  ),
  builder: (_) => _FilterSheet(query: query, thisMonth: thisMonth, countOf: countOf),
);

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.query, required this.thisMonth, required this.countOf});

  final TrekQuery query;
  final int thisMonth;
  final int Function(TrekQuery query) countOf;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late TrekQuery _query = widget.query;

  void _set(TrekQuery query) => setState(() => _query = query);

  Set<T> _flip<T>(Set<T> set, T item) =>
      set.contains(item) ? set.difference({item}) : {...set, item};

  @override
  Widget build(BuildContext context) {
    final count = widget.countOf(_query);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _parts(context),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.palette.line)),
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.gutter, 12, Space.gutter, 4),
                child: SunButton(
                  label: switch (count) {
                    0 => 'No trek has all of this',
                    _ => 'Show ${Format.plural(count, 'trek')}',
                  },
                  onPressed: count == 0 ? null : () => Navigator.of(context).pop(_query),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _parts(BuildContext context) {
    final q = _query;
    final clear = TrekQuery(text: q.text);
    return [
      Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text('Filters', style: Type.title.ink(context))),
          ),
          AnimatedOpacity(
            opacity: q.count == 0 ? 0 : 1,
            duration: Motion.quick,
            child: Pressable(
              onTap: q.count == 0 ? null : () => _set(clear),
              label: 'Clear all filters',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                child: Text(
                  'Clear all',
                  style: Type.smallStrong.copyWith(color: context.palette.sunInk),
                ),
              ),
            ),
          ),
        ],
      ),
      _part(context, 'At its best in'),
      _Months(
        picked: q.month,
        now: widget.thisMonth,
        onPick: (month) =>
            _set(month == q.month ? q.without(TrekFilter.month) : q.copyWith(month: month)),
      ),
      _part(context, 'How long'),
      _chips([
        for (final band in StayBand.values)
          PickChip(
            label: band.label,
            picked: q.stays.contains(band),
            onTap: () => _set(q.copyWith(stays: _flip(q.stays, band))),
          ),
      ]),
      _part(context, 'How hard'),
      Row(
        children: [
          for (final (i, level) in Difficulty.values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _Level(
                level: level,
                picked: q.levels.contains(level),
                onTap: () => _set(q.copyWith(levels: _flip(q.levels, level))),
              ),
            ),
          ],
        ],
      ),
      _part(context, 'Highest point'),
      _chips([
        for (final band in HeightBand.values)
          PickChip(
            label: heightWords(ref, band),
            picked: q.heights.contains(band),
            onTap: () => _set(q.copyWith(heights: _flip(q.heights, band))),
          ),
      ]),
      _part(context, 'Where'),
      _chips([
        for (final region in TrekRegion.values)
          PickChip(
            label: region.label,
            picked: q.regions.contains(region),
            onTap: () => _set(q.copyWith(regions: _flip(q.regions, region))),
          ),
      ]),
      _part(context, 'And it should'),
      _chips([
        PickChip(
          label: 'Suit a first trek, with a guide',
          picked: q.firstTrek,
          onTap: () => _set(q.copyWith(firstTrek: !q.firstTrek)),
        ),
        PickChip(
          label: 'Have dates available',
          picked: q.withDates,
          onTap: () => _set(q.copyWith(withDates: !q.withDates)),
        ),
      ]),
    ];
  }

  Widget _part(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 11),
    child: Semantics(header: true, child: Text(title, style: Type.label.soft(context))),
  );

  Widget _chips(List<Widget> chips) => Wrap(spacing: 8, runSpacing: 8, children: chips);
}

/// Twelve months in two rows, half a year each.
class _Months extends StatelessWidget {
  const _Months({required this.picked, required this.now, required this.onPick});

  final int? picked;
  final int now;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      children: [
        for (final row in const [
          [1, 2, 3, 4, 5, 6],
          [7, 8, 9, 10, 11, 12],
        ])
          Padding(
            padding: EdgeInsets.only(top: row.first == 1 ? 0 : 6),
            child: Row(
              children: [
                for (final month in row)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: month == row.first ? 0 : 6),
                      child: Pressable(
                        onTap: () => onPick(month),
                        depth: .06,
                        selected: month == picked,
                        label: Format.month(month),
                        focusRadius: Corners.controlAll,
                        child: AnimatedContainer(
                          duration: Motion.base,
                          curve: Motion.ascend,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: month == picked ? c.ink : c.sunken,
                            borderRadius: Corners.controlAll,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                Format.monthShort(month),
                                textScaler: MediaQuery.textScalerOf(context)
                                    .clamp(maxScaleFactor: 1.25),
                                style: Type.smallStrong
                                    .vary(width: 90)
                                    .copyWith(color: month == picked ? c.surface : c.ink),
                              ),
                              const SizedBox(height: 2),
                              // This month carries the same small sun as on
                              // every season strip.
                              SizedBox.square(
                                dimension: 5,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: month == now
                                        ? (month == picked ? c.sun : c.sunInk)
                                        : Colors.transparent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A difficulty, with the hill it stands for.
class _Level extends StatelessWidget {
  const _Level({required this.level, required this.picked, required this.onTap});

  final Difficulty level;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .05,
      selected: picked,
      label: level.label,
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.ascend,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        decoration: BoxDecoration(
          color: picked ? c.ink : c.sunken,
          borderRadius: Corners.controlAll,
        ),
        child: Column(
          children: [
            Peaks(level: level.index + 1, height: 16, color: picked ? c.sun : c.ink),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                level.label,
                style: Type.caption.copyWith(color: picked ? c.surface : c.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
