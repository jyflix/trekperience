import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'person_record.dart';
import 'reason_sheet.dart';

/// The batches of somebody who cannot run them for now, because their account
/// is paused or they are no longer an organiser. People have seats on them, and
/// only an admin can call one off.
///
/// Takes no room while there are none.
class StrandedBatches extends ConsumerStatefulWidget {
  const StrandedBatches(this.userId, {super.key});

  final String userId;

  @override
  ConsumerState<StrandedBatches> createState() => _StrandedBatchesState();
}

class _StrandedBatchesState extends ConsumerState<StrandedBatches> {
  static const _few = 4;
  bool _all = false;

  Future<void> _callOff(Batch batch, String trek) async {
    final bookings = [
      for (final booking in ref.read(batchBookingsProvider(batch.id)))
        if (!booking.isCancelled) booking,
    ];
    final back = Format.inr(bookings.fold(0, (sum, booking) => sum + booking.fare.total));
    final leader = ref.read(userByIdProvider(batch.leaderId ?? ''));
    final dates = Format.range(batch.start, batch.end);
    final reason = await askReason(
      context,
      title: 'Call off $trek, $dates?',
      explain:
          '$back goes back to ${Format.plural(bookings.length, 'booking')}, which is all they '
          'paid. They read the reason you give'
          '${leader == null ? '' : ', and so does ${leader.name}, who leads it'}. No real money '
          'moves in this demo.',
      concerns: [
        if (batch.offlineSeats > 0)
          '${Format.plural(batch.offlineSeats, 'seat was', 'seats were')} sold outside the app. '
              'The app cannot tell those people.',
      ],
      // Nobody but the organiser is told why their account is paused.
      ideas: const ['The organiser cannot run it', 'Nobody else could take it over'],
      action: 'Slide to call it off',
      slide: 'Called off',
    );
    if (reason == null || !mounted) return;
    final done = attemptDo(
      context,
      () => ref.read(batchesProvider.notifier).cancel(batch.id, reason: reason),
    );
    if (!done) return;
    Haptics.land();
    showToast(
      context,
      '$trek, $dates, is called off. $back goes back.',
      icon: Icons.event_busy_outlined,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ahead = [
      for (final batch in ref.watch(personRecordProvider(widget.userId)).selling)
        if (ref.watch(isLeftAloneProvider(batch.id))) batch,
    ];
    final taken = [
      for (final batch in ahead)
        if (ref.watch(headsProvider(batch.id)) > 0) batch,
    ];
    if (taken.isEmpty) return const SizedBox.shrink();
    final shown = _all || taken.length <= _few + 1 ? taken : taken.take(_few).toList();
    final empty = ahead.length - taken.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Batches nobody runs'),
        Text(
          [
            'They are off sale, but people have seats. Call one off and everybody gets all their '
                'money back.',
            if (empty > 0)
              '${Format.plural(empty, 'more has', 'more have')} no bookings in the app.',
          ].join(' '),
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 14),
        RowGroup(
          children: [
            for (final batch in shown)
              if (ref.watch(trekByIdProvider(batch.trekId))?.name ?? 'A trek that is gone'
                  case final trek)
                TrailRow(
                  icon: Icons.event_outlined,
                  title: trek,
                  detail:
                      '${Format.range(batch.start, batch.end)}, '
                      '${Format.plural(ref.watch(headsProvider(batch.id)), 'person', 'people')} '
                      'booked',
                  onTap: () => _callOff(batch, trek),
                ),
          ],
        ),
        if (shown.length < taken.length) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(
              label: 'Show all ${taken.length}',
              onPressed: () => setState(() => _all = true),
            ),
          ),
        ],
      ],
    );
  }
}
