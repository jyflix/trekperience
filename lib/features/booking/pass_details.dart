import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../common/reminder_row.dart';
import '../../common/tell_home.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/expenses.dart';
import '../../data/store/guard.dart';
import '../../data/store/prepare.dart';
import '../../data/store/room.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'cancel_trip.dart';
import 'fare_lines.dart';
import 'moved_note.dart';
import 'split_words.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';
import 'who_is_coming.dart';

/// What belongs to a pass but does not fit on it. Lies under the ticket.
class PassDetails extends ConsumerWidget {
  const PassDetails(this.trip, {super.key});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trip(:booking, :batch, :trek) = trip;
    final ahead = trip.isAhead(ref.watch(todayProvider));
    final log = ref.watch(logOfTripProvider(booking.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LeftAloneNote(trip, padding: const EdgeInsets.only(top: 18)),
        MovedNote(trip, padding: const EdgeInsets.only(top: 18)),
        if (ahead) ...[
          const SectionTitle('Before and on the day'),
          RowGroup(
            children: [
              TrailRow(
                icon: Icons.place_outlined,
                title: batch.meetingPoint,
                detail:
                    '${Format.day(batch.start)}, ${batch.reportTime}. '
                    '${Outside.opensMeetingPlace(batch, trek)}',
                onTap: () => Outside.meetingPlace(context, batch, trek),
              ),
              TrailRow(
                icon: Icons.forum_outlined,
                title: 'Batch room',
                detail: roomWords(ref, batch.id),
                onTap: () => context.push(Routes.room(batch.id)),
              ),
              if (trip.bookerGoes)
                TrailRow(
                  icon: Icons.backpack_outlined,
                  title: 'Packing',
                  detail: switch (ref.watch(preparedTripProvider(trek.id))) {
                    // The ticks belong to the trip that comes first.
                    final sooner? when sooner.booking.id != booking.id =>
                      'A fresh list after your trip on ${Format.day(sooner.batch.start)}',
                    _ => packedWords(ref, trek.id),
                  },
                  onTap: () => context.push(Routes.packing(trek.id)),
                ),
              if (canCancel(trip)) WhoIsComingRow(trip),
              if (trip.bookerGoes) TellHomeRow(trek, batch: batch),
              const ReminderRow(),
            ],
          ),
        ],
        SectionTitle(log == null ? 'Money' : 'Afterwards'),
        RowGroup(
          children: [
            if (log != null)
              TrailRow(
                icon: Icons.menu_book_outlined,
                title: 'Your journal entry',
                detail: log.notes.isEmpty ? 'Add notes and photos.' : 'Notes, photos, certificate.',
                onTap: () => context.push(Routes.journalEntry(log.id)),
              ),
            TrailRow(
              icon: Icons.receipt_long_outlined,
              title: booking.isCancelled
                  ? '${Format.inr(booking.returnedInr)} came back'
                  : 'You paid ${Format.inr(booking.paidInr)}',
              detail: [
                if (booking.isCancelled)
                  'Of ${Format.inr(booking.paidInr)}, by ${payWayWords(booking.paidWith)}.'
                else ...[
                  'By ${payWayWords(booking.paidWith)} on ${Format.date(booking.createdAt)}.',
                  if (booking.returnedInr > 0)
                    '${Format.inr(booking.returnedInr)} of it came back.',
                ],
                'Demo payment.',
              ].join(' '),
              onTap: () => showTrailSheet<void>(
                context,
                title: 'What you paid for',
                builder: (_) => FareList(receiptLines(booking, batch), total: booking.paidInr),
              ),
            ),
            if (sharesBills(ref, booking))
              TrailRow(
                icon: Icons.call_split_rounded,
                title: 'Shared bills',
                detail: splitWords(ref, booking),
                onTap: () => context.push(Routes.split(booking.id)),
              ),
            // Their days may go by while nobody is there to call it off.
            if (canCancel(trip) && (ahead || ref.watch(isLeftAloneProvider(batch.id))))
              TrailRow(
                icon: Icons.event_busy_outlined,
                title: 'Cancel this trip',
                danger: true,
                onTap: () => showCancelTrip(context, trip),
              ),
          ],
        ),
        if (booking.isCancelled) ...[
          const SizedBox(height: 14),
          Text(_cancelledWords(ref, booking), style: Type.small.soft(context)),
        ],
      ],
    );
  }
}

/// "Cancelled on 9 Jan 2027.", and by whom and why if it was not them.
String _cancelledWords(WidgetRef ref, Booking booking) {
  final on = Format.date(booking.cancelledAt ?? booking.createdAt);
  final by = booking.cancelledByOther ? ref.watch(userByIdProvider(booking.cancelledById!)) : null;
  return [
    if (booking.cancelledByOther)
      // The name of an admin says nothing to whoever booked.
      '${by?.role == Role.admin ? 'An admin' : by?.company ?? by?.name ?? 'The organiser'} '
          'cancelled this booking on $on.'
    else
      'Cancelled on $on.',
    if (booking.cancelReason.isNotEmpty) asSentence(booking.cancelReason),
  ].join(' ');
}

/// "8 of 22 essentials are in"
String packedWords(WidgetRef ref, String trekId) {
  final (:done, :all) = ref.watch(packedProvider(trekId));
  final musts = ref.watch(essentialsProvider(trekId));
  return done == 0
      ? '$all things on the list'
      : done == all
      ? 'All $all things are in'
      : musts.done == musts.all
      ? 'The essentials are in, $done of $all things'
      : '${musts.done} of ${musts.all} essentials are in';
}

/// Who wrote last in the room.
String roomWords(WidgetRef ref, String batchId) {
  final messages = ref.watch(roomProvider(batchId));
  if (messages.isEmpty) return 'Nobody has written yet';
  final last = messages.last;
  final author = ref.watch(userByIdProvider(last.authorId))?.firstName ?? 'Someone';
  return '$author wrote ${Format.ago(last.at, ref.watch(clockProvider)())}';
}

/// Whether there is anybody to share bills with. Those of a booking that was
/// cancelled stay until nobody wants to read them any more.
bool sharesBills(WidgetRef ref, Booking booking) {
  // A paused account may still read what is owed.
  if (ref.watch(expensesForProvider(booking.id)).isNotEmpty) return true;
  return ref.watch(guardProvider).can(Permission.splitExpenses) &&
      !booking.isCancelled &&
      booking.heads > 1;
}

/// The state of the shared bills in a few words.
String splitWords(WidgetRef ref, Booking booking) {
  final bills = ref.watch(expensesForProvider(booking.id));
  if (bills.isEmpty) return 'Nothing shared yet';
  final sharers = sharersOf(booking, bills);
  final people = [for (final person in sharers) person.id];
  final open = settle(bills, people);
  if (open.isEmpty) return 'Everyone is even';
  final me = sharers.where((person) => person.isSelf).firstOrNull?.id;
  final due = balances(bills, people)[me] ?? 0;
  if (due > 0) return '${Format.inr(due)} to come back to you';
  if (due < 0) return 'You owe ${Format.inr(-due)}';
  return Format.plural(open.length, 'payment left', 'payments left');
}
