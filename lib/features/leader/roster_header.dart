import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'leader_batches.dart';
import 'today_ahead.dart';

/// How many are here, of which batch. The batch's name opens the others.
class RosterHeader extends ConsumerWidget {
  const RosterHeader({
    required this.batch,
    required this.trekName,
    required this.here,
    required this.total,
    required this.searching,
    required this.onSearch,
    super.key,
  });

  final Batch batch;
  final String trekName;
  final int here;
  final int total;
  final bool searching;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final others = ref.watch(ledBatchesProvider).length + ref.watch(pastBatchesProvider).length > 1;
    final away = ref.watch(clockProvider)().daysUntil(batch.start);
    final started = batch.isOver || away <= 0;
    final said = started
        ? '$here of $total ${batch.isOver ? 'were' : 'are'} here'
        : Format.plural(total, 'person', 'people');
    return SliverToBoxAdapter(
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: Space.pageOf(context).copyWith(top: 8, bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (Navigator.of(context).canPop()) ...[
                    RoundAction(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Pressable(
                        onTap: others ? () => _choose(context) : null,
                        label:
                            '$trekName, ${Format.range(batch.start, batch.end)}'
                            '${others ? '. Change batch' : ''}',
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  '$trekName, ${Format.range(batch.start, batch.end)}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Type.label.ink(context),
                                ),
                              ),
                              if (others) ...[
                                const SizedBox(width: 4),
                                Icon(Icons.expand_more_rounded, color: c.inkSoft),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onSearch != null) ...[
                    const SizedBox(width: 8),
                    RoundAction(
                      icon: searching ? Icons.close_rounded : Icons.search_rounded,
                      label: searching ? 'Close search' : 'Search',
                      onPressed: onSearch,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Semantics(
                header: true,
                label: said,
                excludeSemantics: true,
                child: started
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          RollingNumber(here, style: Type.figure(52).copyWith(color: c.ink)),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'of $total ${batch.isOver ? 'were' : 'are'} here',
                              style: Type.display.ink(context),
                            ),
                          ),
                        ],
                      )
                    : Text(said, style: Type.display.ink(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _choose(BuildContext context) =>
      showTrailSheet<void>(context, title: 'Your batches', builder: (_) => const _BatchList());
}

class _BatchList extends ConsumerWidget {
  const _BatchList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    void choose(Batch batch) {
      ref.read(chosenBatchProvider.notifier).choose(batch.id);
      Navigator.of(context).pop();
    }

    final current = ref.watch(currentBatchProvider);
    final ahead = [
      for (final batch in ref.watch(ledBatchesProvider))
        if (batch.id != current?.id) batch,
    ];
    final past = ref.watch(pastBatchesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (current != null)
          TrailRow(
            leading: const SizedBox(width: 46, child: Icon(Icons.hiking_rounded, size: 30)),
            title: ref.watch(trekByIdProvider(current.trekId))?.name ?? 'This trek',
            detail:
                '${now.daysUntil(current.end) < 0 ? 'Not closed yet' : 'Out now'}, '
                '${Format.range(current.start, current.end)}',
            onTap: () => choose(current),
          ),
        for (final batch in ahead) ComingBatch(batch: batch, now: now, onTap: () => choose(batch)),
        for (final batch in past) LedBatch(batch, onTap: () => choose(batch)),
      ],
    );
  }
}
