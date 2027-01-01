import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'batches.dart';
import 'bookings.dart';
import 'clock.dart';
import 'treks.dart';
import 'users.dart';

final batchByIdProvider = Provider.family<Batch?, String>((ref, id) {
  for (final batch in ref.watch(batchesProvider)) {
    if (batch.id == id) return batch;
  }
  return null;
});

/// Whether somebody stands behind a batch: an organiser whose account is in good
/// standing. While there is nobody, no seat on it is sold, because nobody could
/// change the batch or call it off.
final isLookedAfterProvider = Provider.family<bool, String>((ref, batchId) {
  final id = ref.watch(batchByIdProvider(batchId).select((batch) => batch?.organiserId));
  return id != null && (ref.watch(userByIdProvider(id))?.sellsBatches ?? false);
});

/// Whether the people on a batch may leave with all their money because nobody
/// stands behind it. It ends when the organiser is back, and when people have
/// walked it: then only the closing was missed.
final isLeftAloneProvider = Provider.family<bool, String>(
  (ref, batchId) =>
      ref.watch(batchByIdProvider(batchId))?.status == BatchStatus.open &&
      !ref.watch(isLookedAfterProvider(batchId)) &&
      !ref.watch(wasWalkedProvider(batchId)),
);

/// Dates a trekker can still choose, soonest first. Full ones are included so
/// that the list can say so.
final openBatchesForProvider = Provider.family<List<Batch>, String>((ref, trekId) {
  final trek = ref.watch(trekByIdProvider(trekId));
  if (trek == null || trek.status != TrekStatus.live || trek.isClosed) {
    return const [];
  }
  final today = ref.watch(todayProvider);
  return [
    for (final batch in ref.watch(batchesProvider))
      if (batch.trekId == trekId &&
          batch.status == BatchStatus.open &&
          today.daysUntil(batch.start) > 0 &&
          ref.watch(isLookedAfterProvider(batch.id)))
        batch,
  ]..sort(_byStart);
});

final seatsLeftProvider = Provider.family<int, String>((ref, batchId) {
  final batch = ref.watch(batchByIdProvider(batchId));
  if (batch == null) return 0;
  final heads = ref.watch(headsProvider(batchId));
  return math.max(0, batch.capacity - batch.offlineSeats - heads);
});

/// The batches the signed-in person runs, soonest first: the ones a leader
/// leads, the ones an organiser sells, none for anyone else.
final myBatchesProvider = Provider<List<Batch>>((ref) {
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];
  bool mine(Batch batch) => switch (me.role) {
    Role.leader => batch.leaderId == me.id,
    Role.organiser => batch.organiserId == me.id,
    _ => false,
  };
  return ref.watch(batchesProvider).where(mine).toList()..sort(_byStart);
});

/// Who leads a batch, by the id on it. Null without one, and when that person
/// was suspended or no longer is a leader: their batches need somebody else.
final activeLeaderProvider = Provider.family<AppUser?, String?>((ref, id) {
  final user = id == null ? null : ref.watch(userByIdProvider(id));
  return user != null && user.leadsBatches ? user : null;
});

/// Batches of the signed-in organiser that are ahead or under way with nobody
/// to lead them.
final leaderlessProvider = Provider<List<Batch>>((ref) {
  bool needsOne(Batch batch) =>
      (batch.status == BatchStatus.open || batch.status == BatchStatus.onTrail) &&
      ref.watch(activeLeaderProvider(batch.leaderId)) == null &&
      ref.watch(trekByIdProvider(batch.trekId))?.isClosed == false;
  return ref.watch(myBatchesProvider).where(needsOne).toList();
});

/// Whether the signed-in person leads or organises a batch. Decides who sees
/// its roster, pins in its room and hears about its incidents.
final runsBatchProvider = Provider.family<bool, String>((ref, batchId) {
  final batch = ref.watch(batchByIdProvider(batchId));
  final me = ref.watch(currentUserProvider);
  return batch != null && me != null && (batch.leaderId == me.id || batch.organiserId == me.id);
});

/// Whether a batch went without ever being marked as started: its last day is
/// over, and people were checked in to it.
final wasWalkedProvider = Provider.family<bool, String>((ref, batchId) {
  final batch = ref.watch(batchByIdProvider(batchId));
  return batch != null &&
      wasWalked(batch, ref.watch(todayProvider), ref.watch(batchBookingsProvider(batchId)));
});

/// The same for [batch] as it stands [today], with the [bookings] on it.
bool wasWalked(Batch batch, DateTime today, List<Booking> bookings) =>
    batch.status == BatchStatus.open &&
    today.daysUntil(batch.end) < 0 &&
    bookings.any((booking) => !booking.isCancelled && booking.checkedInIds.isNotEmpty);

/// The batch the signed-in leader is out with right now.
final onTrailBatchProvider = Provider<Batch?>((ref) {
  for (final batch in ref.watch(myBatchesProvider)) {
    if (batch.status == BatchStatus.onTrail) return batch;
  }
  return null;
});

/// A leader, and the batch that keeps them away on those dates if there is one.
typedef LeaderOption = ({AppUser leader, Batch? busyWith});

/// Who could lead a batch, free people first.
final leaderOptionsProvider = Provider.family<List<LeaderOption>, String>((ref, batchId) {
  final batch = ref.watch(batchByIdProvider(batchId));
  if (batch == null) return const [];
  final batches = ref.watch(batchesProvider);
  return [
    for (final user in ref.watch(usersProvider))
      if (user.role == Role.leader && !user.suspended)
        (leader: user, busyWith: clashWith(user.id, batch, batches)),
  ]..sort((a, b) {
    if ((a.busyWith == null) != (b.busyWith == null)) {
      return a.busyWith == null ? -1 : 1;
    }
    return a.leader.name.compareTo(b.leader.name);
  });
});

int _byStart(Batch a, Batch b) => a.start.compareTo(b.start);

/// What keeps [leaderId] from leading [batch], among [all] there are.
Batch? clashWith(String leaderId, Batch batch, Iterable<Batch> all) {
  for (final other in all) {
    if (other.id != batch.id &&
        other.leaderId == leaderId &&
        !other.isOver &&
        other.overlaps(batch)) {
      return other;
    }
  }
  return null;
}
