import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/outside.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'scan_desk.dart';
import 'stone_window.dart';

/// How each outcome paints the window.
WindowPaint paintFor(ScanKind kind) => switch (kind) {
  ScanKind.here => (color: Role.leader.cap, ink: Role.leader.onCap, icon: null),
  ScanKind.alreadyHere => (
    color: const Color(0xFF1B5FA3),
    ink: Colors.white,
    icon: Icons.done_all_rounded,
  ),
  ScanKind.otherBatch => (
    color: const Color(0xFFB4540A),
    ink: Colors.white,
    icon: Icons.signpost_rounded,
  ),
  ScanKind.cancelled => (
    color: const Color(0xFFC21E3A),
    ink: Colors.white,
    icon: Icons.block_rounded,
  ),
  ScanKind.unknown || ScanKind.damaged || ScanKind.notAPass => (
    color: const Color(0xFFC21E3A),
    ink: Colors.white,
    icon: Icons.question_mark_rounded,
  ),
};

/// What the last pass said: names to tick, or what is wrong and what to do. The
/// names climb in one after the other.
class ScanCard extends ConsumerWidget {
  const ScanCard({required this.outcome, super.key});

  final ScanOutcome outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, text, calls) = _words(ref);
    final booking = outcome.isHere ? ref.watch(bookingByIdProvider(outcome.booking!.id)) : null;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Type.title.ink(context)),
          const SizedBox(height: 6),
          Text(text, style: Type.body.soft(context)),
          if (booking != null) ...[
            const SizedBox(height: 6),
            ...Ascend.all([
              for (final person in booking.people) _PersonTick(booking: booking, person: person),
            ], from: 2),
          ],
          if (calls != null && calls.phone.isNotEmpty) ...[
            const SizedBox(height: 16),
            QuietButton(
              label: 'Call ${calls.firstName}',
              icon: Icons.call_outlined,
              expand: true,
              onPressed: () => Outside.call(context, calls.phone),
            ),
          ],
        ],
      ),
    );
  }

  /// A title, what it means with what to do, and who can sort it out.
  (String, String, AppUser?) _words(WidgetRef ref) {
    final batch = outcome.batch, booking = outcome.booking;
    final organiser = batch == null ? null : ref.watch(userByIdProvider(batch.organiserId));
    final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId))?.name;
    switch (outcome.kind) {
      case ScanKind.here:
        return (
          '${_party(booking!)} ${booking.heads == 1 ? 'is' : 'are'} in',
          booking.heads == 1
              ? '${booking.code}. Hold up the next pass.'
              : '${booking.code}. Tap anyone who is not standing here.',
          null,
        );
      case ScanKind.alreadyHere:
        return (
          'Already checked in',
          booking!.heads == 1
              ? '${booking.leadName} was ticked before. Nothing to do.'
              : '${_party(booking)} were ticked before. Tap anyone who is not standing here.',
          null,
        );
      case ScanKind.otherBatch:
        final me = ref.watch(currentUserProvider)?.id;
        if (batch == null || trek == null) {
          return ('Another batch', 'The batch on this pass is not running any more.', null);
        }
        if (batch.isOver) {
          return (
            'That trek is over',
            'This pass is for $trek, which ended on ${Format.day(batch.end)}.',
            null,
          );
        }
        if (batch.leaderId == me) {
          final early = ref.watch(clockProvider)().daysUntil(batch.start) > 0;
          return (
            early ? 'Too early' : 'Another of your batches',
            'This pass is for your $trek batch on ${Format.day(batch.start)}.',
            null,
          );
        }
        final leader = batch.leaderId == null ? null : ref.watch(userByIdProvider(batch.leaderId!));
        return (
          'Another batch',
          'This pass is for $trek, ${Format.range(batch.start, batch.end)}'
              '${leader == null ? '. It has no leader yet.' : ', with ${leader.name}.'}',
          leader ?? organiser,
        );
      case ScanKind.cancelled:
        final on = booking?.cancelledAt, by = booking?.cancelledById;
        final canceller = by == null ? null : ref.watch(userByIdProvider(by));
        return (
          'This booking is cancelled',
          '${booking?.cancelledByOther ?? false ? canceller?.name ?? 'Your organiser' : booking?.leadName} '
              'cancelled ${on == null ? 'it' : 'on ${Format.day(on)}'}, and the '
              'seats may be sold again. Ask ${organiser?.firstName ?? 'your organiser'} before you '
              'take them along.',
          organiser,
        );
      case ScanKind.unknown:
        return (
          'No such booking',
          'The pass is in order, but ${outcome.code} is not on this phone. Look for their name on '
              'the roster, and ask your organiser.',
          null,
        );
      case ScanKind.damaged:
        return (
          'Damaged or changed',
          'The check on this pass does not add up, so do not trust what it says. Type the code '
              'under it: the roster knows who they are.',
          null,
        );
      case ScanKind.notAPass:
        return (
          'Not a boarding pass',
          'That is some other code. Ask them to open their pass in Trekperience.',
          null,
        );
    }
  }

  static String _party(Booking booking) =>
      booking.heads == 1 ? booking.leadName : '${booking.leadName} and ${booking.heads - 1} more';
}

/// A name with the stone that says whether they are here. Tapping turns it.
class _PersonTick extends ConsumerWidget {
  const _PersonTick({required this.booking, required this.person});

  final Booking booking;
  final Participant person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = booking.checkedInIds.contains(person.id);
    final bookings = ref.read(bookingsProvider.notifier);
    return Pressable(
      onTap: () {
        final done = attemptDo(
          context,
          () => here
              ? bookings.undoCheckIn(booking.id, person.id)
              : bookings.checkIn(booking.id, person.id),
        );
        if (done) Haptics.land();
      },
      depth: .015,
      selected: here,
      label: '${person.name} is ${here ? '' : 'not '}here',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              RoadStone(
                cap: Role.leader.cap,
                unpainted: !here,
                width: 36,
                planted: false,
                onCap: here ? Icon(Icons.check_rounded, color: Role.leader.onCap) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  person.name,
                  style: Type.heading.copyWith(
                    color: here ? context.palette.ink : context.palette.inkSoft,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(here ? 'Here' : 'Not here', style: Type.small.soft(context)),
            ],
          ),
        ),
      ),
    );
  }
}
