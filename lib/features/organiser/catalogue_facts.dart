import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/samples.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/reviews.dart';
import '../../data/store/studio_draft.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'access_card.dart';
import 'batch_seed.dart';
import 'batch_sheet.dart';
import 'catalogue_entries.dart';
import 'catalogue_year.dart';
import 'departure_row.dart';
import 'studio_send.dart';

/// Everything an organiser asks about the trek in the middle of the rail.
/// Stays in place while the treks go by, so that its figures and its year turn
/// into those of the next.
class CatalogueFacts extends ConsumerWidget {
  const CatalogueFacts(this.entry, {super.key});

  final CatalogueEntry entry;

  static const _shown = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = entry.trek;
    final now = ref.watch(clockProvider)();
    final waiting =
        entry.state == CatalogueState.sentBack || entry.state == CatalogueState.inReview;
    final months = <int, int>{};
    for (final d in entry.ahead) {
      months[d.batch.start.month] = (months[d.batch.start.month] ?? 0) + 1;
    }
    final shown = entry.ahead.take(_shown).toList();
    final more = entry.ahead.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (waiting) _Waiting(entry, key: ValueKey(trek.id)) else AccessCard(trek),
        const SizedBox(height: 22),
        if (!waiting) ...[_Figures(entry), const SizedBox(height: 24)],
        CatalogueYear(
          best: trek.bestMonths,
          avoid: trek.avoidMonths,
          now: now.month,
          batchesIn: months,
        ),
        const SizedBox(height: 4),
        Text(
          [
            'Best ${Format.monthList(trek.bestMonths)}.',
            if (trek.avoidMonths.isNotEmpty) 'Stay away ${Format.monthList(trek.avoidMonths)}.',
          ].join(' '),
          style: Type.small.soft(context),
        ),
        if (!waiting)
          Ascend(
            key: ValueKey(trek.id),
            rise: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                SectionTitle(
                  'Your next dates',
                  action: more > 0 ? 'All ${entry.ahead.length}' : null,
                  onAction: more > 0 ? () => context.go(Routes.batches) : null,
                ),
                if (shown.isEmpty)
                  Text(
                    entry.state == CatalogueState.closed
                        ? 'No new dates while it is closed.'
                        : 'None at the moment.',
                    style: Type.body.soft(context),
                  ),
                for (final (i, d) in shown.indexed)
                  DepartureRow(
                    departure: d,
                    byDate: true,
                    seed: i + 2,
                    onTap: () => showBatch(context, d.batch.id),
                  ),
                if (entry.canOpenBatch) ...[
                  const SizedBox(height: 14),
                  SunButton(
                    label: shown.isEmpty ? 'Open a batch' : 'Open another batch',
                    icon: Icons.add_rounded,
                    onPressed: () {
                      ref.read(batchSeedProvider.notifier).plant(trekId: trek.id);
                      context.push(Routes.newBatch);
                    },
                  ),
                ],
                const SizedBox(height: 20),
                _OnSale(entry),
              ],
            ),
          ),
      ],
    );
  }
}

/// What people thought of it, and how many came.
class _Figures extends ConsumerWidget {
  const _Figures(this.entry);

  final CatalogueEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = entry.trek;
    final rated = trek.ratingCount > 0;
    final samples = ref
        .watch(reviewsForProvider(trek.id))
        .where((review) => review.isSample)
        .length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Figure(
            value: RollingNumber(
              rated ? trek.rating : 0,
              decimals: rated ? 1 : 0,
              style: Type.figure(38).ink(context),
            ),
            words: rated
                ? 'from ${countWithSamples(trek.ratingCount, samples, one: 'review', many: 'reviews')}'
                : 'reviews so far',
            icon: rated ? Icons.star_rounded : null,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _Figure(
            value: RollingNumber(entry.people, style: Type.figure(38).ink(context)),
            words: entry.people == 1 ? 'person booked with you' : 'people booked with you',
          ),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.words, this.icon});

  final Widget value;
  final String words;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: value),
            ),
            if (icon case final icon?) ...[
              const SizedBox(width: 5),
              Icon(icon, size: 24, color: context.palette.sun),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(words, style: Type.small.soft(context)),
      ],
    ),
  );
}

/// A listing on its way through the admin's hands.
class _Waiting extends ConsumerWidget {
  const _Waiting(this.entry, {super.key});

  final CatalogueEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final back = entry.state == CatalogueState.sentBack;
    final approval = entry.approval;
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingRoad(at: entry.trek.status),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                back ? 'The admin sent it back' : 'An admin is reading it',
                style: Type.heading.ink(context),
              ),
              const SizedBox(height: 6),
              Text(
                back
                    ? (approval?.reason.trim().isNotEmpty ?? false)
                          ? approval!.reason.trim()
                          : 'They left no reason. Ask them, or look through it once more.'
                    : 'Sent ${approval == null ? 'a while ago' : Format.ago(approval.submittedAt, now)}. '
                          'Members cannot see it until they say yes.',
                style: Type.body.soft(context),
              ),
              if (!back && (approval?.note.isNotEmpty ?? false)) ...[
                const SizedBox(height: 10),
                Text('You wrote: ${approval!.note}', style: Type.small.soft(context)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (back)
          SunButton(
            label: 'Put it right and send it again',
            icon: Icons.edit_outlined,
            onPressed: () => _change(context, ref),
          )
        else
          QuietButton(
            label: 'Change something',
            icon: Icons.edit_outlined,
            expand: true,
            onPressed: () => _change(context, ref),
          ),
      ],
    );
  }

  Future<void> _change(BuildContext context, WidgetRef ref) async {
    final waiting = ref.read(waitingDraftProvider);
    final trek = entry.trek;
    if (waiting != null && waiting.trekId != trek.id) {
      final name = waiting.calledSoFar;
      final swap = await showTrailSheet<bool>(
        context,
        title: waiting.name.trim().isEmpty
            ? 'You are still writing another trek'
            : 'You are still writing $name',
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'The studio holds one trek at a time. What you wrote there would be lost.',
              style: Type.body.soft(sheet),
            ),
            const SizedBox(height: 20),
            SunButton(label: 'Go on with $name', onPressed: () => Navigator.of(sheet).pop(false)),
            const SizedBox(height: 10),
            QuietButton(
              label: 'Drop it and open ${trek.name}',
              expand: true,
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
          ],
        ),
      );
      if (swap == null || !context.mounted) return;
      if (swap) ref.read(studioDraftProvider.notifier).reopen(trek);
    } else if (waiting == null) {
      ref.read(studioDraftProvider.notifier).reopen(trek);
    }
    await context.push(Routes.studio);
  }
}

/// Takes a trek of their own off the list and puts it back. Says who can where
/// they cannot.
class _OnSale extends ConsumerWidget {
  const _OnSale(this.entry);

  final CatalogueEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = entry.trek;
    final paused = trek.status == TrekStatus.paused;
    if (!entry.isOwn) {
      return Text(
        paused
            ? 'An admin has paused this trek for everybody, and only an admin can bring it back.'
            : 'You did not list this trek, so only an admin can pause it. Your own batches you '
                  'can call off under Batches.',
        style: Type.small.soft(context),
      );
    }
    final booked = entry.ahead.fold(0, (sum, d) => sum + d.heads);
    return Panel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(paused ? 'Paused' : 'Open to members', style: Type.bodyStrong.ink(context)),
                const SizedBox(height: 2),
                Text(
                  paused
                      ? 'Nobody can find or book it.${booked > 0 ? ' ${Format.plural(booked, 'person', 'people')} '
                                  'who booked before keep their places.' : ''}'
                      : 'Pause it and it leaves the list. Whoever has booked keeps their place.',
                  style: Type.small.soft(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            label: 'Open to members',
            child: Switch(
              value: !paused,
              onChanged: (open) => attemptDo(
                context,
                () => ref.read(treksProvider.notifier).setPaused(trek.id, !open),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
