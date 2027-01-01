import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'batch_news.dart';
import 'batch_views.dart';
import 'bookings.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'room.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

export 'batch_views.dart';

/// Every batch there is, in no particular order.
final batchesProvider = NotifierProvider<BatchesNotifier, List<Batch>>(BatchesNotifier.new);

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
    peek(auditProvider.notifier).record(
      'Opened ${trek.name}, ${shortDate(batch.start)}: ${counted(batch.capacity, 'seat')} '
      'at ${rupees(batch.priceInr)}.',
    );
    if (leaderId == null) return batch;
    assignLeader(batch.id, leaderId);
    return _find(batch.id);
  }

  /// Changes a batch that has not started. Everyone who booked hears about new
  /// days, a new time or a new meeting point, with the [reason]. When the days
  /// change they may also leave with all their money for a while. When the trek
  /// has been closed there is nothing left to change: cancel the batch instead.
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
    String reason = '',
  }) {
    final before = _mine(id, Permission.manageBatches);
    if (before.status != BatchStatus.open) {
      throw const StoreRefusal(
        Refusal.tooLate,
        'Only a batch that has not started can be changed.',
      );
    }
    _refuseWalked(before);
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

    if (!after.hasDaysOf(before)) {
      peek(bookingsProvider.notifier).moveAll(before, after, reason);
    }
    BatchNews(this, before, after, reason: reason)
      ..tell(leaderToo: !changesHands)
      ..record();
    if (changesHands) _handOver(after, leads, knownFrom: before.start);
  }

  /// Puts [leaderId] in charge, or nobody when it is null.
  void assignLeader(String id, String? leaderId) {
    final batch = _mine(id, Permission.assignLeaders);
    if (batch.leaderId == leaderId) return;
    if (batch.isOver) {
      throw const StoreRefusal(Refusal.tooLate, 'This batch is over.');
    }
    if (leaderId != null) _checkLeader(leaderId, batch);
    _handOver(batch, leaderId, knownFrom: batch.start);
  }

  /// Whoever goes is told by the day they know, [knownFrom]: when the days
  /// change in the same step, the new ones would mean nothing to them.
  void _handOver(Batch batch, String? leaderId, {required DateTime knownFrom}) {
    final leader = leaderId == null ? null : peek(userByIdProvider(leaderId));
    final after = leaderId == null ? batch.withoutLeader() : batch.copyWith(leaderId: leaderId);
    _put(after);
    BatchNews(this, batch, after).tellWhoLeads();

    final notices = peek(noticesProvider.notifier);
    final what = '${_trekName(batch)}, ${shortDate(batch.start)}';
    if (leaderId != null) {
      notices.send(
        to: leaderId,
        kind: NoticeKind.batch,
        title: 'You are leading $what',
        body: 'Meet at ${batch.meetingPoint}, ${Format.time(batch.reportsAt)}.',
        route: Routes.roster,
      );
    }
    if (batch.leaderId case final previous?) {
      peek(roomMessagesProvider.notifier).takeDown(batch.id, previous);
      notices.send(
        to: previous,
        kind: NoticeKind.batch,
        title: 'You are no longer leading ${_trekName(batch)}, ${shortDate(knownFrom)}',
        body: leader == null
            ? 'The organiser has taken you off this batch.'
            : '${leader.name} is taking this batch.',
        route: Routes.roster,
        isSetback: true,
      );
    }
    peek(auditProvider.notifier).record(
      leader == null ? 'Took the leader off $what' : 'Put ${leader.name} in charge of $what',
    );
  }

  /// Calls a batch off. Everyone who booked gets all their money back.
  ///
  /// Its organiser does this. While their account is paused, or they are no
  /// longer an organiser, an admin can, or the people who booked would be left
  /// hanging.
  void cancel(String id, {String reason = ''}) {
    final batch = guard.can(Permission.managePeople)
        ? _leftBehind(id)
        : _mine(id, Permission.manageBatches);
    final byAdmin = batch.organiserId != me.id;
    if (batch.status != BatchStatus.open) {
      throw StoreRefusal(
        Refusal.tooLate,
        batch.isOver
            ? 'This batch is already over.'
            : 'This batch is on the trail. Complete it instead.',
      );
    }
    _refuseWalked(batch);
    _put(batch.copyWith(status: BatchStatus.cancelled));
    peek(bookingsProvider.notifier).refundAll(batch, reason.trim());
    if (batch.leaderId case final leaderId?) {
      peek(noticesProvider.notifier).send(
        to: leaderId,
        kind: NoticeKind.batch,
        title: '${_trekName(batch)} is called off',
        body: _because('The batch of ${shortDate(batch.start)} will not run.', reason),
        route: Routes.roster,
        isSetback: true,
      );
    }
    final organiser = peek(userByIdProvider(batch.organiserId));
    if (byAdmin && organiser != null) {
      peek(noticesProvider.notifier).send(
        to: organiser.id,
        kind: NoticeKind.batch,
        title: '${_trekName(batch)}, ${shortDate(batch.start)}, is called off',
        body: _because(
          'An admin did this while you could not. Everybody who booked gets all their money back.',
          reason,
        ),
        isSetback: true,
      );
    }
    final whose = byAdmin && organiser != null ? ' of ${organiser.company ?? organiser.name}' : '';
    peek(
      auditProvider.notifier,
    ).record(_because('Cancelled ${_trekName(batch)}, ${shortDate(batch.start)}$whose.', reason));
  }

  /// Moves a batch on: open, then on the trail, then completed. Its organiser
  /// and its leader may. Completing one closes its bookings and stamps the
  /// passport of everyone who was checked in.
  ///
  /// One that nobody marked as started can be completed once its last day is
  /// over, if people were checked in: they walked, and only a button was missed.
  void setStatus(String id, BatchStatus status) {
    if (status == BatchStatus.cancelled) return cancel(id);
    final batch = _run(id);
    if (batch.status == status) return;
    final isNext = switch ((batch.status, status)) {
      (BatchStatus.open, BatchStatus.onTrail) => true,
      (BatchStatus.onTrail, BatchStatus.completed) => true,
      (BatchStatus.open, BatchStatus.completed) => wasWalked(
        batch,
        now,
        peek(batchBookingsProvider(id)),
      ),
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

  /// The batch, if nobody is there any more who could run it.
  Batch _leftBehind(String id) {
    guard.require(Permission.managePeople);
    final batch = _find(id);
    if (peek(isLookedAfterProvider(id))) {
      throw const StoreRefusal(Refusal.notYours, 'Its organiser can call this batch off.');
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

  /// A batch that people have walked is only waiting to be closed. Moving it or
  /// calling it off would take the walk out of their passports.
  void _refuseWalked(Batch batch) {
    if (wasWalked(batch, now, peek(batchBookingsProvider(batch.id)))) {
      throw const StoreRefusal(
        Refusal.tooLate,
        'This batch has been walked. Mark it as completed instead.',
      );
    }
  }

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
      _ when batch.priceInr < 1 => 'Say what one seat costs.',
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
    // Somebody who cannot lead any more is in nobody's way.
    if (peek(activeLeaderProvider(leaderId)) == null) return;
    final clash = clashWith(leaderId, batch, state);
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
}

String _because(String sentence, String reason) =>
    reason.trim().isEmpty ? sentence : '$sentence ${asSentence(reason)}';
