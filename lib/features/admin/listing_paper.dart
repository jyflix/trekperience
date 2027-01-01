import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../common/trek_stone.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/elevation_profile.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'listing_checks.dart';
import 'paper_parts.dart';

/// A trek somebody wants to list, as members would meet it, with the things in
/// it that do not add up.
class ListingPaper extends ConsumerWidget {
  const ListingPaper(this.approval, {required this.scroll, super.key});

  final Approval approval;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(approval.trekId ?? ''));
    if (trek == null) {
      return PaperBody(
        approval: approval,
        scroll: scroll,
        children: [Text('This trek is gone.', style: Type.title.ink(context))],
      );
    }
    final organiser = ref.watch(userByIdProvider(approval.userId));
    final checks = listingChecks(trek);
    return PaperBody(
      approval: approval,
      scroll: scroll,
      children: [
        Center(
          child: TrekStone(
            trek: trek,
            width: 176,
            canSave: false,
            onTap: () => context.push(Routes.trek(trek.id)),
          ),
        ),
        const SizedBox(height: 16),
        Text(trek.tagline, style: Type.heading.ink(context), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        _AccessLine(trek),
        if (checks.isNotEmpty) ...[
          const PaperHeading('Ask about this first'),
          for (final check in checks)
            PaperPoint(check, icon: Icons.help_outline_rounded, color: context.palette.warn),
        ],
        const PaperHeading('The walk'),
        TrekFacts(trek: trek),
        const SizedBox(height: 18),
        ElevationProfile(
          points: [
            for (final point in trek.waypoints)
              (km: point.km, altitudeM: point.altitudeM.toDouble(), name: point.name),
          ],
          feet: ref.feet,
          height: 170,
          scrubbable: false,
        ),
        const SizedBox(height: 14),
        for (final day in trek.itinerary) _DayLine(day),
        const PaperHeading('Months'),
        SeasonStrip(
          best: trek.bestMonths,
          avoid: trek.avoidMonths,
          now: ref.watch(todayProvider).month,
        ),
        const SizedBox(height: 10),
        Text(
          [
            'Good in ${Format.monthList(trek.bestMonths)}',
            if (trek.avoidMonths.isNotEmpty) 'not in ${Format.monthList(trek.avoidMonths)}',
          ].join(', '),
          style: Type.small.soft(context),
        ),
        const PaperHeading('What members would read'),
        Text(trek.story, style: Type.body.ink(context)),
        const SizedBox(height: 14),
        for (final (label, text) in [
          ('Safety', trek.safetyNote),
          (
            'Permits',
            trek.permits.map((p) => '${p.name}, ${p.where}. ${p.note}'.trim()).join('\n'),
          ),
          ('Water', trek.water),
          ('Signal', trek.signal),
          ('Getting there', trek.gettingThere),
          ('Sources', trek.sources.join('\n')),
        ])
          _Said(label: label, text: text),
        const PaperHeading('Sent in by'),
        if (organiser != null)
          PersonRow(
            user: organiser,
            detail: [?organiser.company, organiser.city].join(', '),
            onTap: () => context.push(Routes.person(organiser.id)),
          ),
        if (approval.note.isNotEmpty) ...[const SizedBox(height: 8), PaperNote(approval.note)],
        const SizedBox(height: 10),
        TrailRow(
          title: 'Open the whole trek page',
          icon: Icons.open_in_full_rounded,
          onTap: () => context.push(Routes.trek(trek.id)),
        ),
      ],
    );
  }
}

/// Whether anyone may walk there, and how old that answer is.
class _AccessLine extends StatelessWidget {
  const _AccessLine(this.trek);

  final Trek trek;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Tag(
        trek.access.label,
        tone: trek.access == Access.open ? Tone.good : Tone.warn,
        icon: trek.access == Access.open ? Icons.lock_open_rounded : Icons.badge_outlined,
      ),
      const SizedBox(height: 7),
      Text(
        [
          if (trek.accessNote.isNotEmpty) trek.accessNote,
          trek.checkedOn.isEmpty
              ? 'Nobody has said when this was checked.'
              : 'Checked on ${Format.date(DateTime.parse(trek.checkedOn))}.',
        ].join(' '),
        style: Type.small.soft(context),
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class _DayLine extends ConsumerWidget {
  const _DayLine(this.day);

  final TrekDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 26, child: Text('${day.day}', style: Type.figure(21).ink(context))),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                day.title,
                style: Type.bodyStrong.copyWith(color: context.palette.ink, height: 1.25),
              ),
              const SizedBox(height: 2),
              Text(
                day.km == 0
                    ? 'By road'
                    : '${Format.km(day.km)}, ${ref.altitude(day.fromM)} to ${ref.altitude(day.toM)}',
                style: Type.small.soft(context),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One thing the listing says, or the fact that it does not.
class _Said extends StatelessWidget {
  const _Said({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Type.smallStrong.ink(context)),
        const SizedBox(height: 2),
        Text(
          text.isEmpty ? 'Not given' : text,
          style: text.isEmpty
              ? Type.body.copyWith(color: context.palette.warn)
              : Type.body.ink(context),
        ),
      ],
    ),
  );
}
