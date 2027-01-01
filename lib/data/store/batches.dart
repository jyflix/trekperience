import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'bookings.dart';
import 'clock.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// Every batch there is, in no particular order.
final batchesProvider = NotifierProvider<BatchesNotifier, List<Batch>>(BatchesNotifier.new);

final batchByIdProvider = Provider.family<Batch?, String>((ref, id) {
  for (final batch in ref.watch(batchesProvider)) {
    if (batch.id == id) return batch;
  }
  return null;
});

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
          today.daysUntil(batch.start) > 0)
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

/// Whether the signed-in person leads or organises a batch. Decides who sees
/// its roster, pins in its room and hears about its incidents.
final runsBatchProvider = Provider.family<bool, String>((ref, batchId) {
  final batch = ref.watch(batchByIdProvider(batchId));
  final me = ref.watch(currentUserProvider);
  return batch != null && me != null && (batch.leaderId == me.id || batch.organiserId == me.id);
});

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
        (leader: user, busyWith: _clash(user.id, batch, batches)),
  ]..sort((a, b) {
    if ((a.busyWith == null) != (b.busyWith == null)) {
      return a.busyWith == null ? -1 : 1;
    }
    return a.leader.name.compareTo(b.leader.name);
  });
});

int _byStart(Batch a, Batch b) => a.start.compareTo(b.start);

Batch? _clash(String leaderId, Batch batch, Iterable<Batch> all) {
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

class BatchesNotifier extends PersistedList<Batch> with SeededState {
  @override
  String storeKey() => 'batches';

  @override
  List<Batch> pick(SeedWorld world) => world.batches;

  @override
  Batch readItem(Json json) => Batch.fromJson(json);

  @override
  Json writeItem(Batch item) => item.toJson();

  /// Opens a new date, with [leaderId] in charge if there is one. It is bookable
  /// as soon as this returns.
  Batch create({
    required String trekId,
    required DateTime start,
    int? days,
    required int capacity,
    int offlineSeats = 0,
    required int priceInr,
    required String meetingPoint,
    String reportAt = '06:30',
    String note = '',
    String? leaderId,
  }) {
    guard.require(Permission.manageBatches);
    if (leaderId != null) guard.require(Permission.assignLeaders);
    final me = this.me;
    final trek = peek(trekByIdProvider(trekId));
    if (trek == null || trek.status != TrekStatus.live) {
      throw const StoreRefusal(Refusal.invalid, 'Batches can only be opened on a live trek.');
    }
    if (trek.isClosed) throw StoreRefusal.trekClosed(trek);
    final batch = Batch(
      id: ids.next('ba'),
      trekId: trekId,
      organiserId: me.id,
      start: start.dateOnly,
      days: days ?? trek.days,
      capacity: capacity,
      offlineSeats: offlineSeats,
      priceInr: priceInr,
      meetingPoint: meetingPoint.trim(),
      reportAt: reportAt,
      note: note.trim(),
    );
    _checkDate(batch, trek);
    _check(batch);
    if (leaderId != null) _checkLeader(leaderId, batch);
    state = [...state, batch];
    if (leaderId == null) return batch;
    assignLeader(batch.id, leaderId);
    return _find(batch.id);
  }

  /// Changes a batch that has not started. Everyone who booked hears about a
  /// new date, time or meeting point. When the trek has been closed there is
  /// nothing left to change: cancel the batch instead.
  ///
  /// [leaderId] puts somebody else in charge in the same step, or nobody, so
  /// that new dates only have to suit whoever comes, and nothing has changed
  /// when they do not.
  void update(
    String id, {
    DateTime? start,
    int? days,
    int? capacity,
    int? offlineSeats,
    int? priceInr,
    String? meetingPoint,
    String? reportAt,
    String? note,
    String? Function()? leaderId,
  }) {
    final before = _mine(id, Permission.manageBatches);
    if (before.status != BatchStatus.open) {
      throw const StoreRefusal(
        Refusal.tooLate,
        'Only a batch that has not started can be changed.',
      );
    }
    final trek = peek(trekByIdProvider(before.trekId));
    if (trek != null && trek.isClosed) throw StoreRefusal.trekClosed(trek);
    final after = before.copyWith(
      start: start?.dateOnly,
      days: days,
      capacity: capacity,
      offlineSeats: offlineSeats,
      priceInr: priceInr,
      meetingPoint: meetingPoint?.trim(),
      reportAt: reportAt,
      note: note?.trim(),
    );
    // Only a new date has to lie ahead: on the morning of departure the
    // meeting point can still change.
    if (!before.start.isSameDay(after.start)) {
      _checkDate(after, trek);
    }
    _check(after);
    final booked = peek(headsProvider(id));
    if (after.capacity < after.offlineSeats + booked) {
      throw StoreRefusal(
        Refusal.invalid,
        '${counted(after.offlineSeats + booked, 'seat is', 'seats are')} '
        'already sold, so the batch cannot be smaller than that.',
      );
    }
    final leads = leaderId == null ? before.leaderId : leaderId();
    final changesHands = leads != before.leaderId;
    if (changesHands) guard.require(Permission.assignLeaders);
    if (leads != null) changesHands ? _checkLeader(leads, after) : _checkFree(leads, after);
    _put(after);

    final moved =
        !before.start.isSameDay(after.start) ||
        before.reportAt != after.reportAt ||
        before.meetingPoint != after.meetingPoint;
    if (moved) {
      _tellEveryone(
        after,
        title: 'New plan for ${_trekName(after)}',
        body:
            'Report at ${after.meetingPoint} on ${shortDate(after.start)}, '
            '${after.reportAt}.',
        // Whoever comes hears the whole plan below, and whoever goes does not
        // need it.
        leaderToo: !changesHands,
      );
    }
    if (changesHands) assignLeader(id, leads);
  }

  /// Puts [leaderId] in charge, or nobody when it is null.
  void assignLeader(String id, String? leaderId) {
    final batch = _mine(id, Permission.assignLeaders);
    if (batch.leaderId == leaderId) return;
    if (batch.isOver) {
      throw const StoreRefusal(Refusal.tooLate, 'This batch is over.');
    }
    final leader = leaderId == null ? null : _checkLeader(leaderId, batch);
    _put(leaderId == null ? batch.withoutLeader() : batch.copyWith(leaderId: leaderId));

    final notices = peek(noticesProvider.notifier);
    final what = '${_trekName(batch)}, ${shortDate(batch.start)}';
    if (leaderId != null) {
      notices.send(
        to: leaderId,
        kind: NoticeKind.batch,
        title: 'You are leading $what',
        body: 'Meet at ${batch.meetingPoint}, ${batch.reportAt}.',
        route: Routes.roster,
      );
    }
    if (batch.leaderId case final previous?) {
      notices.send(
        to: previous,
        kind: NoticeKind.batch,
        title: 'You are no longer leading $what',
        body: leader == null
            ? 'The organiser has taken you off this batch.'
            : '${leader.name} is taking this batch.',
        route: Routes.roster,
      );
    }
    peek(auditProvider.notifier).record(
      leader == null ? 'Took the leader off $what' : 'Put ${leader.name} in charge of $what',
    );
  }

  /// Calls a batch off. Everyone who booked gets all their money back.
  void cancel(String id, {String reason = ''}) {
    final batch = _mine(id, Permission.manageBatches);
    if (batch.status != BatchStatus.open) {
      throw StoreRefusal(
        Refusal.tooLate,
        batch.isOver
            ? 'This batch is already over.'
            : 'This batch is on the trail. Complete it instead.',
      );
    }
    _put(batch.copyWith(status: BatchStatus.cancelled));
    peek(bookingsProvider.notifier).refundAll(batch, reason.trim());
    if (batch.leaderId case final leaderId?) {
      peek(noticesProvider.notifier).send(
        to: leaderId,
        kind: NoticeKind.batch,
        title: '${_trekName(batch)} is called off',
        body: _because('The batch of ${shortDate(batch.start)} will not run.', reason),
        route: Routes.roster,
      );
    }
    peek(auditProvider.notifier)
        .record(_because('Cancelled ${_trekName(batch)}, ${shortDate(batch.start)}.', reason));
  }

  /// Moves a batch on: open, then on the trail, then completed. Its organiser
  /// and its leader may. Completing one closes its bookings and stamps the
  /// passport of everyone who was checked in.
  void setStatus(String id, BatchStatus status) {
    if (status == BatchStatus.cancelled) return cancel(id);
    final batch = _run(id);
    if (batch.status == status) return;
    final isNext = switch ((batch.status, status)) {
      (BatchStatus.open, BatchStatus.onTrail) => true,
      (BatchStatus.onTrail, BatchStatus.completed) => true,
      _ => false,
    };
    if (!isNext) {
      throw StoreRefusal(
        Refusal.tooLate,
        'A batch that is ${batch.status.label.toLowerCase()} cannot become '
        '${status.label.toLowerCase()}.',
      );
    }
    if (now.daysUntil(batch.start) > 0) {
      throw StoreRefusal(Refusal.invalid, 'This batch starts on ${shortDate(batch.start)}.');
    }
    final trek = peek(trekByIdProvider(batch.trekId));
    if (status == BatchStatus.onTrail && trek != null && trek.isClosed) {
      throw StoreRefusal.trekClosed(trek);
    }
    _put(batch.copyWith(status: status));
    if (status == BatchStatus.completed) {
      peek(bookingsProvider.notifier).completeAll(batch);
    }
  }

  // Rules

  /// The batch, if it belongs to the signed-in organiser.
  Batch _mine(String id, Permission permission) {
    guard.require(permission);
    final batch = _find(id);
    if (batch.organiserId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'That batch belongs to another organiser.');
    }
    return batch;
  }

  /// The batch, if the signed-in person organises or leads it.
  Batch _run(String id) {
    if (guard.can(Permission.manageBatches)) {
      return _mine(id, Permission.manageBatches);
    }
    guard.require(Permission.briefBatch);
    final batch = _find(id);
    if (batch.leaderId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'Someone else is leading that batch.');
    }
    return batch;
  }

  Batch _find(String id) =>
      peek(batchByIdProvider(id)) ??
      (throw const StoreRefusal(Refusal.notFound, 'That batch is gone.'));

  void _checkDate(Batch batch, Trek? trek) {
    if (now.daysUntil(batch.start) < 1) {
      throw const StoreRefusal(Refusal.invalid, 'Pick a date after today.');
    }
    if (trek != null && trek.avoidMonths.contains(batch.start.month)) {
      throw StoreRefusal(Refusal.invalid, '${trek.name} is closed or unsafe that month.');
    }
  }

  void _check(Batch batch) {
    final problem = switch (batch) {
      _ when batch.days < 1 => 'A batch lasts at least one day.',
      _ when batch.capacity < 1 => 'A batch needs at least one seat.',
      _ when batch.offlineSeats < 0 || batch.offlineSeats > batch.capacity =>
        'Seats sold outside the app cannot be more than the batch holds.',
      _ when batch.priceInr < 0 => 'The price cannot be negative.',
      _ when batch.meetingPoint.isEmpty => 'Say where people should meet.',
      _ => null,
    };
    if (problem != null) throw StoreRefusal(Refusal.invalid, problem);
  }

  /// Whoever [leaderId] is, if they can take [batch].
  AppUser _checkLeader(String leaderId, Batch batch) {
    final leader = peek(userByIdProvider(leaderId));
    if (leader == null || leader.role != Role.leader || leader.suspended) {
      throw const StoreRefusal(Refusal.invalid, 'Pick someone who is an active trek leader.');
    }
    _checkFree(leaderId, batch);
    return leader;
  }

  void _checkFree(String leaderId, Batch batch) {
    final clash = _clash(leaderId, batch, state);
    if (clash == null) return;
    final name = peek(userByIdProvider(leaderId))?.firstName ?? 'The leader';
    throw StoreRefusal(
      Refusal.clash,
      '$name is on ${_trekName(clash)} from ${shortDate(clash.start)} to '
      '${shortDate(clash.end)}.',
    );
  }

  // Small jobs

  void _put(Batch batch) =>
      state = [for (final other in state) other.id == batch.id ? batch : other];

  String _trekName(Batch batch) => peek(trekByIdProvider(batch.trekId))?.name ?? 'Your trek';

  void _tellEveryone(
    Batch batch, {
    required String title,
    required String body,
    bool leaderToo = true,
  }) {
    final notices = peek(noticesProvider.notifier);
    for (final booking in peek(bookingsProvider)) {
      if (booking.batchId != batch.id || booking.isCancelled) continue;
      notices.send(
        to: booking.userId,
        kind: NoticeKind.batch,
        title: title,
        body: body,
        route: Routes.pass(booking.id),
      );
    }
    if (batch.leaderId case final leaderId? when leaderToo) {
      notices.send(
        to: leaderId,
        kind: NoticeKind.batch,
        title: title,
        body: body,
        route: Routes.roster,
      );
    }
  }
}

String _because(String sentence, String reason) =>
    reason.trim().isEmpty ? sentence : '$sentence ${reason.trim()}';
