import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart' show asSentence;
import 'cancel_trip.dart';
import 'trip_lookup.dart';

/// Whether its owner may still leave [trip] with all the money, because the
/// organiser changed the days they booked.
bool leavesFree(Trip trip, DateTime today) {
  final moved = trip.booking.moved;
  return moved != null && canCancel(trip) && today.daysUntil(moved.freeUntil) >= 0;
}

/// What the organiser changed about the days of a trip, why, and how long one
/// may leave with everything. Says nothing once that is over, or when nothing
/// was changed.
class MovedNote extends ConsumerWidget {
  const MovedNote(this.trip, {this.padding = EdgeInsets.zero, super.key});

  final Trip trip;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trip(:booking, :batch) = trip;
    final moved = booking.moved;
    if (moved == null || !leavesFree(trip, ref.watch(todayProvider))) {
      return const SizedBox.shrink();
    }
    return _Note(
      padding: padding,
      title: moved.start.isSameDay(batch.start)
          ? 'This trip now ends on ${Format.day(batch.end)}'
          : 'This trip has moved to ${Format.day(batch.start)}',
      words: [
        // Not “you booked”: the days may have changed more than once.
        'It was ${Format.range(moved.start, moved.end)}, and it is now '
            '${Format.range(batch.start, batch.end)}.',
        if (moved.reason.isNotEmpty) asSentence(moved.reason),
        'If that does not suit you, cancel by ${Format.day(moved.freeUntil)} and all '
            '${Format.inr(booking.fare.total)} comes back.',
      ].join(' '),
    );
  }
}

/// That nobody stands behind a trip for now, and that its owner may leave with
/// everything for as long as that lasts. Says nothing otherwise.
class LeftAloneNote extends ConsumerWidget {
  const LeftAloneNote(this.trip, {this.padding = EdgeInsets.zero, super.key});

  final Trip trip;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canCancel(trip) || !ref.watch(isLeftAloneProvider(trip.batch.id))) {
      return const SizedBox.shrink();
    }
    final booking = trip.booking;
    return _Note(
      padding: padding,
      title: '${organiserOf(ref, trip)} has stopped selling seats',
      words:
          '${booking.heads == 1 ? 'Your seat stays' : 'Your ${booking.heads} seats stay'} booked, '
          'but until this is settled nobody can change the batch, and only an admin can call it '
          'off. If you cancel before that, all ${Format.inr(booking.fare.total)} comes back.',
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.title, required this.words, required this.padding});

  final String title;
  final String words;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Panel(
      color: context.palette.warnWash,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Type.bodyStrong.ink(context)),
          const SizedBox(height: 4),
          Text(words, style: Type.small.ink(context)),
        ],
      ),
    ),
  );
}
