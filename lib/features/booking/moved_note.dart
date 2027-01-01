import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart' show asSentence;
import 'cancel_trip.dart';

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
    return Padding(
      padding: padding,
      child: Panel(
        color: context.palette.warnWash,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              moved.start.isSameDay(batch.start)
                  ? 'This trip now ends on ${Format.day(batch.end)}'
                  : 'This trip has moved to ${Format.day(batch.start)}',
              style: Type.bodyStrong.ink(context),
            ),
            const SizedBox(height: 4),
            Text(
              [
                'You booked ${Format.range(moved.start, moved.end)}, and it is now '
                    '${Format.range(batch.start, batch.end)}.',
                if (moved.reason.isNotEmpty) asSentence(moved.reason),
                'If that does not suit you, cancel by ${Format.day(moved.freeUntil)} and all '
                    '${Format.inr(booking.fare.total)} comes back.',
              ].join(' '),
              style: Type.small.ink(context),
            ),
          ],
        ),
      ),
    );
  }
}
