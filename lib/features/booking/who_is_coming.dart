import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/choice_sheet.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'cancel_trip.dart';
import 'person_sheet.dart';
import 'refund_slope.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';

/// On the pass: somebody cannot come, and the others still want to.
class WhoIsComingRow extends ConsumerWidget {
  const WhoIsComingRow(this.trip, {super.key});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TrailRow(
    icon: Icons.manage_accounts_outlined,
    title: 'Change who is coming',
    detail: ref.watch(currentUserProvider)?.suspended ?? false
        ? 'You can give up a seat'
        : trip.booking.heads == 1
        ? 'Somebody else can take the seat'
        : 'Another name, or one seat less',
    onTap: () => _pickPerson(context, ref),
  );

  Future<void> _pickPerson(BuildContext context, WidgetRef ref) async {
    final booking = trip.booking;
    final person = booking.heads == 1
        ? booking.people.single
        : await showTrailSheet<Participant>(
            context,
            title: 'Who cannot come?',
            builder: (sheet) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final person in booking.people)
                  TrailRow(
                    icon: Icons.person_outline_rounded,
                    title: person.name,
                    detail: booking.checkedInIds.contains(person.id)
                        ? 'Checked in, so this name stays'
                        : person.isSelf
                        ? 'You'
                        : null,
                    onTap: booking.checkedInIds.contains(person.id)
                        ? null
                        : () => Navigator.of(sheet).pop(person),
                  ),
              ],
            ),
          );
    if (person == null || !context.mounted) return;
    final me = ref.read(currentUserProvider);
    // A paused account may only give up what it has.
    final mayReplace = me != null && !me.suspended;
    await showChoices(
      context,
      title: person.isSelf ? 'If you cannot come' : 'If ${firstName(person.name)} cannot come',
      choices: [
        if (mayReplace)
          SheetChoice(
            icon: Icons.swap_horiz_rounded,
            title: 'Somebody else takes the seat',
            detail: 'Nothing to pay. The pass and its code stay the same.',
            then: () => _replace(context, person),
          ),
        // Typed in like a friend, they would not be on a trip of their own.
        if (mayReplace && ref.read(needsSeatProvider(trip.batch.id)))
          SheetChoice(
            icon: Icons.hiking_rounded,
            title: 'I take the seat myself',
            detail: 'Nothing to pay. The pass and its code stay the same.',
            then: () => _replace(
              context,
              person,
              by: Participant(
                name: me.name,
                age: 0,
                phone: me.phone,
                bloodGroup: me.bloodGroup,
                isSelf: true,
              ),
            ),
          ),
        SheetChoice(
          icon: Icons.person_remove_outlined,
          title: booking.heads == 1 ? 'Cancel this trip' : 'Give up this seat',
          danger: true,
          then: () =>
              booking.heads == 1 ? showCancelTrip(context, trip) : _giveUp(context, trip, person),
        ),
      ],
    );
  }

  /// Asks about whoever comes instead of [gone], or about the signed-in person
  /// when it is them: [by].
  Future<void> _replace(BuildContext context, Participant gone, {Participant? by}) async {
    final edit = await showPersonSheet(
      context,
      person: by,
      title: by == null ? 'Who comes instead?' : null,
      save: by == null ? 'Put them on the pass' : 'Put me on the pass',
    );
    if (edit is! PersonSaved || !context.mounted) return;
    final next = edit.person;
    final container = ProviderScope.containerOf(context, listen: false);
    void put({bool sure = false}) {
      final done = attemptDo(
        context,
        () => container
            .read(bookingsProvider.notifier)
            .replacePerson(trip.booking.id, gone.id, next, sureOfNames: sure),
      );
      if (!done) return;
      Haptics.land();
      showToast(
        context,
        '${next.isSelf ? 'You come' : '${firstName(next.name)} comes'} instead of '
        '${gone.isSelf ? 'you' : firstName(gone.name)}.',
        icon: Icons.check_rounded,
      );
    }

    final already = container.read(myPeopleOnProvider(trip.batch.id));
    if (namesakeIn([next], already) == null) return put();
    await showChoices(
      context,
      title: '${next.name}, ${next.age}, already has a seat on this batch',
      choices: [
        SheetChoice(
          icon: Icons.person_add_alt_1_outlined,
          title: 'It is somebody else',
          detail: 'With the same name and age',
          then: () => put(sure: true),
        ),
        SheetChoice(icon: Icons.undo_rounded, title: 'Leave it as it was', then: () {}),
      ],
    );
  }
}

Future<void> _giveUp(BuildContext context, Trip trip, Participant person) async {
  final refund = await showTrailSheet<int>(
    context,
    title: person.isSelf ? 'Give up your seat?' : 'Give up the seat of ${firstName(person.name)}?',
    builder: (_) => _GiveUpSheet(trip, person),
  );
  if (refund == null || !context.mounted) return;
  showToast(
    context,
    refund == 0
        ? 'The seat is given up. It was too close to the start for a refund.'
        : 'The seat is given up. ${Format.inr(refund)} goes back by '
              '${payWayWords(trip.booking.paidWith)}, in this demo.',
    icon: Icons.check_rounded,
  );
}

/// What comes back for one seat, and the slide that gives it up.
class _GiveUpSheet extends ConsumerStatefulWidget {
  const _GiveUpSheet(this.trip, this.person);

  final Trip trip;
  final Participant person;

  @override
  ConsumerState<_GiveUpSheet> createState() => _GiveUpSheetState();
}

class _GiveUpSheetState extends ConsumerState<_GiveUpSheet> {
  String? _refusal;

  Future<bool> _giveUp(int promisedInr) async {
    late final int refund;
    final refusal = refusalOf(() {
      refund = ref
          .read(bookingsProvider.notifier)
          .giveUpSeat(widget.trip.booking.id, widget.person.id, promisedInr: promisedInr);
    });
    if (refusal != null) {
      // The sheet may have been open since yesterday.
      ref.invalidate(clockProvider);
      setState(() => _refusal = refusal);
      return false;
    }
    closeSheetSoon(context, refund);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.trip.booking;
    final c = context.palette;
    final share = booking.fare.shareOf(booking.heads).total;
    final now = refundStepsOf(ref, widget.trip, totalInr: share).first;
    final left = booking.heads - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(Format.inr(now.amountInr), style: Type.figure(46, weight: 700).copyWith(color: c.ink)),
        const SizedBox(height: 4),
        Text(
          now.percent == 0
              ? 'comes back today. This seat was ${Format.inr(share)} with GST.'
              : 'comes back today. That is ${now.percent}% of ${Format.inr(share)}, what this '
                    'seat was with GST.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 16),
        Text(
          'The other ${left == 1 ? 'seat stays' : '$left seats stay'} booked at the same price, '
          'extras included. The seat is free again, and this cannot be undone.',
          style: Type.body.ink(context),
        ),
        const SizedBox(height: 6),
        Text('Demo payment. No money moves.', style: Type.small.soft(context)),
        if (_refusal case final refusal?) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(refusal, style: Type.bodyStrong.copyWith(color: c.danger)),
          ),
        ],
        const SizedBox(height: 20),
        SlideToConfirm(
          label: 'Slide to give it up',
          doneLabel: 'Given up',
          onConfirmed: () => _giveUp(now.amountInr),
        ),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Keep the seat',
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
