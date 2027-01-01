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
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/expenses.dart';
import '../../data/store/guard.dart';
import '../../data/store/room.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'cancel_trip.dart';
import 'fare_lines.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';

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
        if (ahead) ...[
          const SectionTitle('Before and on the day'),
          RowGroup(
            children: [
              TrailRow(
                icon: Icons.place_outlined,
                title: batch.meetingPoint,
                detail:
                    '${Format.day(batch.start)}, ${batch.reportTime}. '
                    'Opens ${shortPlaceName(trek.base.name)} in your maps app.',
                onTap: () => Outside.map(context, trek.base.lat, trek.base.lng, trek.base.name),
              ),
              TrailRow(
                icon: Icons.forum_outlined,
                title: 'Batch room',
                detail: roomWords(ref, batch.id),
                onTap: () => context.push(Routes.room(batch.id)),
              ),
              TrailRow(
                icon: Icons.backpack_outlined,
                title: 'Packing',
                detail: packedWords(ref, trek.id),
                onTap: () => context.push(Routes.packing(trek.id)),
              ),
              TellHomeRow(trek, batch: batch),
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
                  ? '${Format.inr(booking.refundInr ?? 0)} came back'
                  : 'You paid ${Format.inr(booking.fare.total)}',
              detail: booking.isCancelled
                  ? 'Of ${Format.inr(booking.fare.total)}, by ${payWayWords(booking.paidWith)}. Demo payment.'
                  : 'By ${payWayWords(booking.paidWith)} on ${Format.date(booking.createdAt)}. Demo payment.',
              onTap: () => showTrailSheet<void>(
                context,
                title: 'What you paid for',
                builder: (_) => FareList(receiptLines(booking, batch), total: booking.fare.total),
              ),
            ),
            if (!booking.isCancelled &&
                booking.heads > 1 &&
                ref.watch(guardProvider).can(Permission.splitExpenses))
              TrailRow(
                icon: Icons.call_split_rounded,
                title: 'Shared bills',
                detail: splitWords(ref, booking),
                onTap: () => context.push(Routes.split(booking.id)),
              ),
            if (ahead && canCancel(trip))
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
          Text(
            'Cancelled on ${Format.date(booking.cancelledAt ?? booking.createdAt)}.',
            style: Type.small.soft(context),
          ),
        ],
      ],
    );
  }
}

/// "12 of 38 in the rucksack"
String packedWords(WidgetRef ref, String trekId) {
  final (:done, :all) = ref.watch(packedProvider(trekId));
  return done == 0
      ? '$all things on the list'
      : done == all
      ? 'All $all things are in'
      : '$done of $all in the rucksack';
}

/// Who wrote last in the room.
String roomWords(WidgetRef ref, String batchId) {
  final messages = ref.watch(roomProvider(batchId));
  if (messages.isEmpty) return 'Nobody has written yet';
  final last = messages.last;
  final author = ref.watch(userByIdProvider(last.authorId))?.firstName ?? 'Someone';
  return '$author wrote ${Format.ago(last.at, ref.watch(clockProvider)())}';
}

/// The state of the shared bills in a few words.
String splitWords(WidgetRef ref, Booking booking) {
  final bills = ref.watch(expensesForProvider(booking.id));
  if (bills.isEmpty) return 'Nothing shared yet';
  final people = [for (final person in booking.people) person.id];
  final open = settle(bills, people);
  if (open.isEmpty) return 'Everyone is even';
  final me = booking.people.where((person) => person.isSelf).firstOrNull?.id;
  final due = balances(bills, people)[me] ?? 0;
  if (due > 0) return '${Format.inr(due)} to come back to you';
  if (due < 0) return 'You owe ${Format.inr(-due)}';
  return Format.plural(open.length, 'payment left', 'payments left');
}
