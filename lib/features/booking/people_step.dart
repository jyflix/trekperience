import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/heights.dart';
import '../../common/longest_walk.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'booking_draft.dart';
import 'person_sheet.dart';
import 'step_frame.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';
import 'walker_badge.dart';

/// Opens the sheet for somebody new and puts them on the booking.
Future<void> addSomeone(BuildContext context, WidgetRef ref, String trekId) async {
  final edit = await showPersonSheet(context);
  if (edit is! PersonSaved || !context.mounted) return;
  Haptics.land();
  ref.read(bookingDraftProvider(trekId).notifier).add(edit.person);
}

/// Opens the sheet for the person who books.
Future<void> editMe(BuildContext context, WidgetRef ref, String trekId, Participant me) async {
  final edit = await showPersonSheet(context, person: me, isNew: false);
  if (!context.mounted) return;
  final draft = ref.read(bookingDraftProvider(trekId).notifier);
  switch (edit) {
    case PersonSaved(:final person):
      draft.setMe(age: person.age, bloodGroup: person.bloodGroup);
    case PersonRemoved():
      draft.setComing(coming: false);
    case null:
  }
}

/// Second stop: who. Each name here is one of the walkers on the ridge above.
class PeopleStep extends ConsumerWidget {
  const PeopleStep({required this.trek, required this.onOtherDates, this.trouble, super.key});

  final Trek trek;
  final VoidCallback onOtherDates;
  final String? trouble;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(draftBatchProvider(trek.id));
    if (batch == null) return const SizedBox();
    final people = ref.watch(draftPeopleProvider(trek.id));
    final draft = ref.watch(bookingDraftProvider(trek.id));
    final left = ref.watch(seatsLeftProvider(batch.id));
    final needsSeat = ref.watch(needsSeatProvider(batch.id));
    final already = ref.watch(myPeopleOnProvider(batch.id));
    final me = people.where((person) => person.isSelf).firstOrNull;
    final gap = ref.watch(draftGapProvider(trek.id));
    final minor = people.where((person) => person.age < adultAge && person.age > 0).firstOrNull;
    final wrong = switch (gap) {
      PeopleGap.seats =>
        '${left == 1 ? 'Only 1 seat is' : 'Only $left seats are'} left on these dates, and you '
            'are ${people.length}. Take someone off, or pick other dates.',
      PeopleGap.adult when minor != null =>
        '${minor.isSelf ? 'You are' : '${firstName(minor.name)} is'} ${minor.age}. Someone who '
            'is 18 or older has to be on the same booking.',
      PeopleGap.twice => _twiceWords(namesakeIn(people, already)!, already),
      _ => trouble,
    };
    final before = _companions(ref, [...people, ...already]);
    final cheaper = groupWords(people.length, seatsLeft: left);

    return StepFrame(
      title: 'Who is going?',
      trouble: wrong,
      children: [
        if (!needsSeat) ...[
          Text(
            '${ref.watch(leadsProvider(batch.id)) ? 'You lead this batch' : 'You already have a seat on this batch'}, '
            'so this booking is for your friends.',
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 14),
        ],
        RowGroup(
          children: [
            if (me != null)
              TrailRow(
                leading: const WalkerBadge(0),
                title: me.name,
                detail: me.age > 0 ? 'You, ${me.age}' : 'You. Add your age.',
                trailing: const _EditMark(),
                onTap: () => editMe(context, ref, trek.id, me),
              )
            else if (needsSeat)
              TrailRow(
                icon: Icons.person_add_alt_1_outlined,
                title: 'Add yourself',
                detail: 'You are booking for others only.',
                onTap: () =>
                    ref.read(bookingDraftProvider(trek.id).notifier).setComing(coming: true),
              ),
            for (final (i, person) in draft.others.indexed)
              TrailRow(
                leading: WalkerBadge(i + (me == null ? 0 : 1)),
                title: person.name,
                detail: ['${person.age}', if (person.phone.isNotEmpty) person.phone].join(', '),
                trailing: const _EditMark(),
                onTap: () => _edit(context, ref, i, person),
              ),
            if (people.length < left)
              TrailRow(
                icon: Icons.add_rounded,
                title: people.isEmpty ? 'Add someone' : 'Add someone else',
                detail: '${Format.plural(left - people.length, 'seat', 'seats')} still free',
                onTap: () => addSomeone(context, ref, trek.id),
              ),
          ],
        ),
        if (before.isNotEmpty && people.length < left) ...[
          const SizedBox(height: 20),
          Text('Trekked with you before', style: Type.small.soft(context)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final person in before)
                PickChip(
                  label: '${person.name}, ${person.age}',
                  icon: Icons.add_rounded,
                  picked: false,
                  onTap: () {
                    Haptics.land();
                    ref.read(bookingDraftProvider(trek.id).notifier).add(person);
                  },
                ),
            ],
          ),
        ],
        if (cheaper != null) ...[
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.groups_rounded, size: 21, color: context.palette.good),
              const SizedBox(width: 9),
              Expanded(child: Text(cheaper, style: Type.body.ink(context))),
            ],
          ),
        ],
        if (me != null) _Readiness(trek: trek, batch: batch, onOtherDates: onOtherDates),
      ],
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, int index, Participant person) async {
    final edit = await showPersonSheet(context, person: person, isNew: false);
    if (!context.mounted) return;
    final draft = ref.read(bookingDraftProvider(trek.id).notifier);
    switch (edit) {
      case PersonSaved(:final person):
        draft.replace(index, person);
      case PersonRemoved():
        draft.removeAt(index);
        showToast(
          context,
          '${firstName(person.name)} is off the booking.',
          action: 'Undo',
          onAction: undoing(
            context,
            (store) => store.read(bookingDraftProvider(trek.id).notifier).insert(index, person),
          ),
        );
      case null:
    }
  }

  static String _twiceWords(Participant twice, List<Participant> already) =>
      '${twice.name}, ${twice.age}, '
      '${already.any(twice.isNamesakeOf) ? 'already has a seat on these dates' : 'is on this list twice'}. '
      'Take them off here, unless this is somebody else of the same name and age.';

  /// Who was there on a trek this person finished, latest first. Leaves out the
  /// [taken], who have a seat on these dates or are about to get one.
  static List<Participant> _companions(WidgetRef ref, List<Participant> taken) {
    final seen = {for (final person in taken) person.name.toLowerCase()};
    return [
      for (final trip in ref.watch(myTripsProvider).reversed)
        if (trip.booking.bookerWalked)
          for (final person in trip.booking.people)
            if (!person.isSelf &&
                trip.booking.checkedInIds.contains(person.id) &&
                seen.add(person.name.toLowerCase()))
              person.copyWith(id: ''),
    ].take(4).toList();
  }
}

/// What the size of the group does to the price, when it is worth knowing.
/// Nobody is sent looking for more people than there are seats.
String? groupWords(int heads, {required int seatsLeft}) {
  final now = Fare.groupDiscountPct(heads);
  for (var more = 1; more <= 2 && heads + more <= seatsLeft; more++) {
    final then = Fare.groupDiscountPct(heads + more);
    if (then <= now) continue;
    final who = more == 1 ? 'One more person' : 'Two more people';
    return now == 0
        ? '$who, and the trek costs $then% less for all of you.'
        : 'You get $now% off the trek. $who makes it $then%.';
  }
  return now == 0 ? null : 'You get $now% off the trek as a group of $heads.';
}

class _EditMark extends StatelessWidget {
  const _EditMark();

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.edit_outlined, size: 20, color: context.palette.inkFaint);
}

/// How ready the person who books is, and whether these dates leave them the
/// time to train. Only ever about themselves.
class _Readiness extends ConsumerWidget {
  const _Readiness({required this.trek, required this.batch, required this.onOtherDates});

  final Trek trek;
  final Batch batch;
  final VoidCallback onOtherDates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    if (me == null) return const SizedBox();
    final c = context.palette;
    final score = ReadinessScore.forTrek(me, trek);
    final hint = ref.heightsIn(score.parts.reduce((a, b) => b.score < a.score ? b : a).hint);
    final weeks = wholeWeeks(ref.watch(todayProvider).daysUntil(batch.start));
    final tooSoon = !score.isReady && weeks < score.weeksToReady;
    final isGuess = me.fitness.longestWalkKm == 0;
    final later = ref
        .watch(openBatchesForProvider(trek.id))
        .any(
          (other) =>
              wholeWeeks(ref.watch(todayProvider).daysUntil(other.start)) >= score.weeksToReady &&
              ref.watch(seatsLeftProvider(other.id)) > 0,
        );
    final time = score.isReady
        ? hint
        : 'About ${Format.plural(score.weeksToReady, 'week', 'weeks')} of training would get you '
              'there. ${weeks == 0 ? 'These dates are days away.' : 'You have $weeks.'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Are you ready for it?'),
        Pressable(
          // Nobody is told to train before they have said how far they walk.
          onTap: () => isGuess ? askLongestWalk(context) : context.push(Routes.training),
          depth: .012,
          focusRadius: Corners.cardAll,
          label:
              '${score.label}, ${score.score} of 100 for ${trek.name}. '
              '${isGuess ? hint : '$time Opens your training.'}',
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c.surface, borderRadius: Corners.cardAll),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RingGauge(
                  value: score.score / 100,
                  size: 66,
                  stroke: 7,
                  color: score.isReady ? c.good : (tooSoon ? c.warn : c.sun),
                  child: RollingNumber(
                    score.score,
                    style: Type.figure(21, weight: 680).copyWith(color: c.ink),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(score.label, style: Type.label.ink(context)),
                      const SizedBox(height: 2),
                      Text(time, style: Type.small.soft(context)),
                      if (!score.isReady) ...[
                        const SizedBox(height: 6),
                        Text(hint, style: Type.small.soft(context)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: c.inkFaint),
              ],
            ),
          ),
        ),
        if (tooSoon && later) ...[
          const SizedBox(height: 12),
          QuietButton(
            label: 'See dates that leave you time',
            icon: Icons.calendar_month_outlined,
            expand: true,
            onPressed: onOtherDates,
          ),
        ],
      ],
    );
  }
}
