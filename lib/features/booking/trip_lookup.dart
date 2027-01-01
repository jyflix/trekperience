import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/journal.dart';
import '../../data/store/prepare.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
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

/// The name the organiser of [trip] sells under.
String organiserOf(WidgetRef ref, Trip trip) {
  final organiser = ref.watch(userByIdProvider(trip.batch.organiserId));
  return organiser?.company ?? organiser?.name ?? 'the organiser';
}

/// What the signed-in person wrote down about a trip, if they walked it.
final logOfTripProvider = Provider.family<TrekLog?, String>((ref, bookingId) {
  final trip = ref.watch(tripByIdProvider(bookingId));
  if (trip == null) return null;
  for (final log in ref.watch(myLogsProvider)) {
    if (!log.simulated &&
        log.trekId == trip.trek.id &&
        trip.batch.dayNumberOn(log.startedAt) != null) {
      // Of a trek that was recorded in parts, the one that earned the stamp.
      return ref.watch(passportProvider).expeditionOf(log.id)?.stampedBy ?? log;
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

/// Whether the signed-in person leads this batch.
final leadsProvider = Provider.family<bool, String>((ref, batchId) {
  final me = ref.watch(currentUserProvider)?.id;
  return me != null && ref.watch(batchByIdProvider(batchId))?.leaderId == me;
});

/// Whether the signed-in person would need a seat to go along. Not if they have
/// one, or lead the batch.
final needsSeatProvider = Provider.family<bool, String>(
  (ref, batchId) =>
      ref.watch(ownSeatProvider(batchId)) == null && !ref.watch(leadsProvider(batchId)),
);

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
