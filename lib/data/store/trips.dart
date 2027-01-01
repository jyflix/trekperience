import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'batches.dart';
import 'bookings.dart';
import 'clock.dart';
import 'treks.dart';
import 'users.dart';

/// A booking together with what was booked.
class Trip {
  const Trip({required this.booking, required this.batch, required this.trek});

  final Booking booking;
  final Batch batch;
  final Trek trek;

  /// Still to come, or happening now.
  bool isAhead(DateTime now) =>
      !booking.isCancelled &&
      booking.status != BookingStatus.completed &&
      now.daysUntil(batch.end) >= 0;

  /// 0 on the day it starts, negative after that.
  int daysToGo(DateTime now) => now.daysUntil(batch.start);

  /// Whether the person who booked goes along, and not only people they booked
  /// for.
  bool get bookerGoes => booking.bookerGoes;
}

/// The signed-in person's bookings, soonest departure first. Some may be for
/// other people only: see [Trip.bookerGoes].
final myTripsProvider = Provider<List<Trip>>((ref) {
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];
  return [
    for (final booking in ref.watch(bookingsProvider))
      if (booking.userId == me.id)
        if ((
              ref.watch(batchByIdProvider(booking.batchId)),
              ref.watch(trekByIdProvider(booking.trekId)),
            )
            case (final batch?, final trek?))
          Trip(booking: booking, batch: batch, trek: trek),
  ]..sort((a, b) => a.batch.start.compareTo(b.batch.start));
});

final myBookingsProvider = Provider<List<Booking>>(
  (ref) => [for (final trip in ref.watch(myTripsProvider)) trip.booking],
);

/// Everyone the signed-in person has a seat for on a batch, themselves included.
final myPeopleOnProvider = Provider.family<List<Participant>, String>(
  (ref, batchId) => [
    for (final booking in ref.watch(myBookingsProvider))
      if (booking.batchId == batchId && !booking.isCancelled) ...booking.people,
  ],
);

/// The trip to count down to: the one being walked now, else the next one. Only
/// trips the signed-in person goes on themselves.
final nextTripProvider = Provider<Trip?>((ref) {
  final today = ref.watch(todayProvider);
  for (final trip in ref.watch(myTripsProvider)) {
    if (trip.bookerGoes && trip.isAhead(today)) return trip;
  }
  return null;
});
