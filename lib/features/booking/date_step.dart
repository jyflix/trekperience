import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access_note.dart';
import 'batch_calendar.dart';
import 'booking_draft.dart';
import 'month_painter.dart';
import 'step_frame.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';

/// First stop: when. A calendar to see the weeks, and a list to read them.
class DateStep extends ConsumerWidget {
  const DateStep({required this.trek, this.trouble, super.key});

  final Trek trek;

  /// What the store said no to, when the date is what has to change.
  final String? trouble;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batches = ref.watch(openBatchesForProvider(trek.id));
    final picked = ref.watch(draftBatchProvider(trek.id));
    if (batches.isEmpty) return const SizedBox();

    void pick(Batch batch) {
      if (ref.read(seatsLeftProvider(batch.id)) == 0 || batch.id == picked?.id) return;
      Haptics.tap();
      ref.read(bookingDraftProvider(trek.id).notifier).pickBatch(batch.id);
    }

    return StepFrame(
      title: 'When do you want to go?',
      trouble: trouble,
      children: [
        AccessNote(trek),
        const SizedBox(height: 22),
        BatchCalendar(
          batches: batches,
          picked: picked,
          isFull: (batch) => ref.read(seatsLeftProvider(batch.id)) == 0,
          busy: ref.watch(busyDaysProvider),
          today: ref.watch(todayProvider),
          onPick: pick,
        ),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: Corners.cardAll,
          child: ColoredBox(
            color: context.palette.surface,
            child: Column(
              children: [
                for (final (i, batch) in batches.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 18,
                      endIndent: 18,
                      color: context.palette.line,
                    ),
                  _BatchRow(
                    batch: batch,
                    trek: trek,
                    picked: batch.id == picked?.id,
                    onTap: () => pick(batch),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The days the signed-in person is already out, as a trekker or as a leader.
final busyDaysProvider = Provider<List<BusyDays>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (final trip in ref.watch(myTripsProvider))
      if (trip.isAhead(today) && trip.bookerGoes)
        (start: trip.batch.start, end: trip.batch.end, why: 'Your ${trip.trek.name} trip'),
    if (ref.watch(roleProvider) == Role.leader)
      for (final batch in ref.watch(myBatchesProvider))
        if (!batch.isOver && today.daysUntil(batch.end) >= 0)
          (start: batch.start, end: batch.end, why: 'You lead a batch'),
  ];
});

/// Which of [busy] gets in the way of [batch].
BusyDays? clashIn(Iterable<BusyDays> busy, Batch batch) {
  for (final days in busy) {
    if (!days.end.isBefore(batch.start) && !days.start.isAfter(batch.end)) return days;
  }
  return null;
}

class _BatchRow extends ConsumerWidget {
  const _BatchRow({
    required this.batch,
    required this.trek,
    required this.picked,
    required this.onTap,
  });

  final Batch batch;
  final Trek trek;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final left = ref.watch(seatsLeftProvider(batch.id));
    final full = left == 0;
    final organiser = ref.watch(userByIdProvider(batch.organiserId));
    final leader = ref.watch(userByIdProvider(batch.leaderId ?? ''));
    final hasSeat = ref.watch(ownSeatProvider(batch.id)) != null;
    final leads = ref.watch(leadsProvider(batch.id));
    final draft = ref.watch(bookingDraftProvider(trek.id));
    final goes = draft.iAmComing && !hasSeat && !leads;
    final clash = goes ? clashIn(ref.watch(busyDaysProvider), batch) : null;
    final wanted = draft.others.length + (goes ? 1 : 0);
    final month = Format.month(batch.start.month);
    final warnings = [
      if (clash != null) _clashWords(clash),
      if (trek.avoidMonths.contains(batch.start.month))
        'In $month this trail is usually closed or unsafe. Ask the organiser.',
      if (!full && left < wanted)
        'Not enough seats for ${wanted == 2 ? 'both' : 'all $wanted'} of ${goes ? 'you' : 'them'}.',
    ];
    final thisYear = ref.watch(todayProvider).year == batch.start.year;
    return Pressable(
      onTap: full ? null : onTap,
      depth: .012,
      selected: picked,
      child: AnimatedContainer(
        duration: Motion.base,
        color: picked ? c.sunWash : c.surface,
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        child: Opacity(
          opacity: full ? .55 : 1,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: PickRing(picked: picked),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        Text(
                          thisYear ? batch.dates : '${batch.dates} ${batch.start.year}',
                          style: Type.figure(21, weight: 660, width: 88).ink(context),
                        ),
                        Text(
                          Format.inr(batch.priceInr),
                          style: Type.figure(19, weight: 620, width: 84).ink(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(spanWords(batch), style: Type.small.soft(context)),
                        _Seats(left),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${organiser?.company ?? organiser?.name ?? 'The organiser'}, '
                      '${leader == null ? 'leader to be named' : 'led by ${leader.name}'}',
                      style: Type.small.soft(context),
                    ),
                    if (hasSeat || leads) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${hasSeat ? 'You have a seat here' : 'You lead this batch'}. Book more '
                        'for friends.',
                        style: Type.smallStrong.ink(context),
                      ),
                    ],
                    for (final warning in warnings) ...[
                      const SizedBox(height: 6),
                      Text(warning, style: Type.smallStrong.copyWith(color: c.warn)),
                    ],
                    Grow(
                      duration: Motion.settle,
                      child: picked ? _More(batch) : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _clashWords(BusyDays clash) {
    final when = Format.range(clash.start, clash.end);
    return '${clash.why.replaceFirst('Your', 'Runs into your')}, $when.'.replaceFirst(
      'You lead a batch',
      'You lead another batch then',
    );
  }
}

/// Where to be, and what the organiser wants people to know.
class _More extends StatelessWidget {
  const _More(this.batch);

  final Batch batch;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Meet at ${batch.meetingPoint}, ${batch.reportTime}.', style: Type.small.ink(context)),
        if (batch.note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('“${batch.note}”', style: Type.small.ink(context)),
        ],
      ],
    ),
  );
}

class _Seats extends StatelessWidget {
  const _Seats(this.left);

  final int left;

  @override
  Widget build(BuildContext context) => switch (left) {
    0 => const Tag('Full', icon: Icons.event_busy_rounded),
    1 => const Tag('Last seat', tone: Tone.warn),
    <= 5 => Tag('$left seats left', tone: Tone.warn),
    _ => Tag('$left seats left'),
  };
}

/// A ring that fills when its row is the chosen one.
class PickRing extends StatelessWidget {
  const PickRing({required this.picked, super.key});

  final bool picked;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return AnimatedContainer(
      duration: Motion.base,
      curve: Motion.ascend,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: picked ? c.surface : c.surface.withValues(alpha: 0),
        border: Border.all(color: picked ? c.ink : c.inkFaint, width: picked ? 7 : 1.8),
      ),
    );
  }
}
