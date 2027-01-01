import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/journal.dart';
import '../../data/store/prepare.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// A booking with its batch and trek, whoever it belongs to. Null when one of
/// them is gone.
final tripByIdProvider = Provider.family<Trip?, String>((ref, bookingId) {
  final booking = ref.watch(bookingByIdProvider(bookingId));
  if (booking == null) return null;
  final batch = ref.watch(batchByIdProvider(booking.batchId));
  final trek = ref.watch(trekByIdProvider(booking.trekId));
  if (batch == null || trek == null) return null;
  return Trip(booking: booking, batch: batch, trek: trek);
});

/// What the signed-in person wrote down about a trip, if they walked it.
final logOfTripProvider = Provider.family<TrekLog?, String>((ref, bookingId) {
  final trip = ref.watch(tripByIdProvider(bookingId));
  if (trip == null) return null;
  for (final log in ref.watch(myLogsProvider)) {
    if (!log.simulated &&
        log.trekId == trip.trek.id &&
        trip.batch.dayNumberOn(log.startedAt) != null) {
      return log;
    }
  }
  return null;
});

/// How much of a trek's packing list is in the rucksack.
final packedProvider = Provider.family<({int done, int all}), String>((ref, trekId) {
  final list = ref.watch(packingListProvider(trekId));
  final packing = ref.watch(packingProvider(trekId));
  final ids = {for (final item in list) item.id, for (final item in packing.custom) item.id};
  return (done: packing.packed.where(ids.contains).length, all: ids.length);
});

/// The booking on [batchId] that already has a seat for the signed-in person.
final ownSeatProvider = Provider.family<Booking?, String>((ref, batchId) {
  for (final trip in ref.watch(myTripsProvider)) {
    final booking = trip.booking;
    if (booking.batchId == batchId &&
        !booking.isCancelled &&
        booking.people.any((person) => person.isSelf)) {
      return booking;
    }
  }
  return null;
});
