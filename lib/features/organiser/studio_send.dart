import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/trek_stone.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'batch_form_parts.dart';
import 'studio_check.dart';
import 'studio_draft.dart';
import 'studio_parts.dart';

/// The card as members will meet it, the price, and whatever is still missing.
class SendStep extends ConsumerWidget {
  const SendStep({
    required this.draft,
    required this.change,
    required this.onStep,
    required this.onClear,
    super.key,
  });

  final StudioDraft draft;
  final Change change;
  final void Function(StudioStep step, {int? day}) onStep;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final trek = draft.toTrek(today: today);
    final gaps = [
      for (final gap in gapsIn(draft))
        if (gap.step != StudioStep.send) gap,
    ];
    final pages = {for (final gap in gaps) gap.step};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Center(
          child: TrekStone(
            trek: trek.name.isEmpty ? trek.copyWith(name: 'A new trek') : trek,
            width: 204,
            canSave: false,
            note: trek.bestMonths.isEmpty ? null : 'Best ${Format.monthList(trek.bestMonths)}',
            noteTone: Tone.sun,
            onTap: () => onStep(StudioStep.scene),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'This is the card members will see. Tap it to change the scene.',
          style: Type.small.soft(context),
          textAlign: TextAlign.center,
        ),
        Ask(
          'What does it cost from?',
          why:
              'For one person, before ${Fare.gstPct}% GST. Each batch has a price of its own later.',
          child: Semantics(
            label: 'What does it cost from?',
            child: Entry(
              label: '',
              prefix: '₹',
              keyboard: TextInputType.number,
              formatters: const [RupeeFormatter()],
              initial: draft.priceInr == null
                  ? ''
                  : const RupeeFormatter()
                        .formatEditUpdate(
                          TextEditingValue.empty,
                          TextEditingValue(text: '${draft.priceInr}'),
                        )
                        .text,
              onChanged: (v) => change((d) => d.copyWith(priceInr: () => rupeesIn(v))),
            ),
          ),
        ),
        if (gaps.isNotEmpty)
          Ask(
            'Still missing',
            child: RowGroup(
              children: [
                for (final step in pages)
                  _MissingRow(
                    step: step,
                    gaps: [
                      for (final gap in gaps)
                        if (gap.step == step) gap,
                    ],
                    onTap: (day) => onStep(step, day: day),
                  ),
              ],
            ),
          ),
        Ask(
          'A word to the admin',
          why: 'They read every listing before it goes live. Tell them how well you know it.',
          child: Semantics(
            label: 'A word to the admin',
            child: Entry(
              label: '',
              initial: draft.note,
              lines: 3,
              onChanged: (v) => change((d) => d.copyWith(note: v)),
            ),
          ),
        ),
        if (!draft.isBlank) ...[
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(
              label: 'Clear it and start again',
              icon: Icons.delete_outline_rounded,
              onPressed: onClear,
            ),
          ),
        ],
      ],
    );
  }
}

class _MissingRow extends StatelessWidget {
  const _MissingRow({required this.step, required this.gaps, required this.onTap});

  final StudioStep step;
  final List<StudioGap> gaps;
  final ValueChanged<int?> onTap;

  @override
  Widget build(BuildContext context) => TrailRow(
    icon: Icons.edit_note_rounded,
    title: step.label,
    detail: gaps.length > 2
        ? '${gaps.first.words} And ${gaps.length - 1} more.'
        : gaps.map((gap) => gap.words).join(' '),
    onTap: () => onTap(gaps.first.day),
  );
}

/// After sending: where the listing is now, and what happens to it.
class SentView extends StatelessWidget {
  const SentView(this.trek, {super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: '${trek.name} is sent',
    bottom: SunButton(label: 'See your treks', onPressed: () => context.go(Routes.catalogue)),
    children: Ascend.all([
      const ListingRoad(at: TrekStatus.inReview),
      const SizedBox(height: 22),
      Text(
        'An admin reads it next. You get a notice as soon as they have decided, and the trek '
        'is open for batches the moment they say yes.',
        style: Type.body.ink(context),
      ),
      const SizedBox(height: 26),
      Center(
        child: TrekStone(
          trek: trek,
          width: 204,
          canSave: false,
          note: trek.status.label,
          noteTone: Tone.info,
        ),
      ),
      const SizedBox(height: 22),
      Text(
        'In this demo you can be that admin yourself: switch accounts under You.',
        style: Type.small.soft(context),
        textAlign: TextAlign.center,
      ),
    ]),
  );
}

/// How far a listing has come.
class ListingRoad extends StatelessWidget {
  const ListingRoad({required this.at, super.key});

  final TrekStatus at;

  @override
  Widget build(BuildContext context) => StoneRoad(
    cap: Role.organiser.cap,
    stops: [
      const RoadStop('Sent in', done: true, icon: Icons.edit_outlined),
      RoadStop(
        at == TrekStatus.rejected ? 'Sent back' : 'An admin reads it',
        done: at == TrekStatus.live || at == TrekStatus.paused,
        icon: at == TrekStatus.rejected ? Icons.undo_rounded : Icons.menu_book_rounded,
      ),
      RoadStop('Open for batches', done: at == TrekStatus.live, icon: Icons.hiking_rounded),
    ],
  );
}
