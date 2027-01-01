import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/users.dart';
import 'batch_draft.dart';

/// The trek's own card and the line under "Dates" on its page, the way a
/// member will come across this batch.
class BatchPreview extends ConsumerWidget {
  const BatchPreview(this.draft, {this.booked = 0, this.batchId, super.key});

  final BatchDraft draft;
  final int booked;

  /// The batch being changed, which the draft stands in for.
  final String? batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final start = draft.start, end = draft.end;
    final seats = math.max(0, draft.capacity - draft.outside - booked);
    final leader = draft.leaderId == null
        ? null
        : ref.watch(userByIdProvider(draft.leaderId!))?.name;
    final next = [
      ?start,
      for (final batch in ref.watch(openBatchesForProvider(draft.trek.id)))
        if (batch.id != batchId) batch.start,
    ]..sort();
    final few = seats <= 5;
    final words = seats == 0 ? 'Full' : '${few ? 'Only ' : ''}${Format.plural(seats, 'seat')} left';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TrekStone(
            trek: draft.trek,
            width: 196,
            canSave: false,
            note: next.isEmpty ? null : 'Next on ${Format.range(next.first, next.first)}',
            noteTone: Tone.sun,
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          // Side by side while there is room, one under the other when the
          // letters are large.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    start == null || end == null ? 'No date yet' : Format.range(start, end),
                    style: Type.bodyStrong.ink(context),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    leader == null ? 'Leader to be named' : 'With $leader',
                    style: Type.small.soft(context),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Format.inr(draft.priceInr ?? 0), style: Type.figure(19).ink(context)),
                  const SizedBox(height: 5),
                  Text(
                    words,
                    style: few ? Type.smallStrong.tint(c.warn) : Type.small.soft(context),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text('Price per person, before GST and extras.', style: Type.small.soft(context)),
      ],
    );
  }
}
