import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'batches.dart';
import 'bookings.dart';
import 'guard.dart';
import 'health.dart';

/// One person on a batch, as their leader sees them.
class RosterEntry {
  const RosterEntry({required this.participant, required this.booking, this.latest});

  final Participant participant;
  final Booking booking;

  /// Their most recent health check on this batch.
  final HealthReading? latest;

  bool get checkedIn => booking.checkedInIds.contains(participant.id);
}

/// Whether the signed-in person may see who is on a batch. Names, phone numbers
/// and blood groups are for the people running it, and for the safety desk.
final canViewRosterProvider = Provider.family<bool, String>(
  (ref, batchId) =>
      ref.watch(guardProvider).can(Permission.viewRoster) &&
      (ref.watch(runsBatchProvider(batchId)) ||
          ref.watch(guardProvider).can(Permission.runSafetyDesk)),
);

/// Everyone with a seat booked in the app, by name. Empty for people who may
/// not see it: [headsProvider] tells anyone how many are going.
final rosterProvider = Provider.family<List<RosterEntry>, String>((ref, batchId) {
  if (!ref.watch(canViewRosterProvider(batchId))) return const [];
  final latest = <String, HealthReading>{};
  for (final reading in ref.watch(batchHealthProvider(batchId))) {
    latest.putIfAbsent(reading.participantId, () => reading);
  }
  return [
    for (final booking in ref.watch(batchBookingsProvider(batchId)))
      if (!booking.isCancelled)
        for (final person in booking.people)
          RosterEntry(participant: person, booking: booking, latest: latest[person.id]),
  ]..sort((a, b) => a.participant.name.compareTo(b.participant.name));
});
