import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../fares.dart';
import '../seed/seeder.dart';
import 'batches.dart';
import 'clock.dart';
import 'guard.dart';
import 'journal.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'settings.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// Everyone's bookings, newest first. Screens for trekkers want
/// [myTripsProvider].
final bookingsProvider = NotifierProvider<BookingsNotifier, List<Booking>>(BookingsNotifier.new);

final bookingByIdProvider = Provider.family<Booking?, String>((ref, id) {
  for (final booking in ref.watch(bookingsProvider)) {
    if (booking.id == id) return booking;
  }
  return null;
});

/// The bookings on one batch, cancelled ones included, newest first.
final batchBookingsProvider = Provider.family<List<Booking>, String>(
  (ref, batchId) => [
    for (final booking in ref.watch(bookingsProvider))
      if (booking.batchId == batchId) booking,
  ],
);

/// How many people have a seat on a batch through the app.
final headsProvider = Provider.family<int, String>((ref, batchId) {
  var heads = 0;
  for (final booking in ref.watch(batchBookingsProvider(batchId))) {
    if (!booking.isCancelled) heads += booking.heads;
  }
  return heads;
});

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
}

/// The signed-in person's bookings, soonest departure first.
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

/// The trip to count down to: the one being walked now, else the next one.
final nextTripProvider = Provider<Trip?>((ref) {
  final today = ref.watch(todayProvider);
  for (final trip in ref.watch(myTripsProvider)) {
    if (trip.isAhead(today)) return trip;
  }
  return null;
});

/// What happened when a leader scanned a boarding pass.
sealed class CheckInResult {
  const CheckInResult();
}

/// Everyone on the booking is now checked in.
class CheckInOk extends CheckInResult {
  const CheckInOk(this.booking);

  final Booking booking;
}

class CheckInAlreadyIn extends CheckInResult {
  const CheckInAlreadyIn(this.booking);

  final Booking booking;
}

/// A real pass, but for a batch this leader is not running.
class CheckInWrongBatch extends CheckInResult {
  const CheckInWrongBatch(this.batch);

  final Batch? batch;
}

/// No such booking on this phone.
class CheckInUnknown extends CheckInResult {
  const CheckInUnknown();
}

class CheckInCancelled extends CheckInResult {
  const CheckInCancelled(this.booking);

  final Booking booking;
}

class BookingsNotifier extends PersistedList<Booking> with SeededState {
  @override
  String storeKey() => 'bookings';

  @override
  List<Booking> pick(SeedWorld world) => world.bookings;

  @override
  Booking readItem(Json json) => Booking.fromJson(json);

  @override
  Json writeItem(Booking item) => item.toJson();

  /// Takes seats for [people] on a batch.
  ///
  /// Counting the seats and taking them happen in one go with nothing awaited
  /// in between, so two people can never get the last one.
  Booking book({
    required String batchId,
    required List<Participant> people,
    Extras extras = const Extras(),
    String paidWith = 'UPI',
  }) {
    guard.require(Permission.bookTreks);
    final me = this.me;
    if (!peek(flagsProvider).bookingOpen) {
      throw const StoreRefusal(
        Refusal.switchedOff,
        'Booking is paused for now. Please try again later.',
      );
    }
    final batch = _batch(batchId);
    final trek = peek(trekByIdProvider(batch.trekId));
    if (trek != null && trek.isClosed) throw StoreRefusal.trekClosed(trek);
    if (batch.status != BatchStatus.open ||
        trek?.status != TrekStatus.live ||
        now.daysUntil(batch.start) < 1) {
      throw const StoreRefusal(Refusal.tooLate, 'This batch is not open for booking any more.');
    }
    if (people.isEmpty || people.any((person) => person.name.trim().isEmpty)) {
      throw const StoreRefusal(Refusal.invalid, 'Every seat needs a name.');
    }
    if (people.any((person) => person.isSelf) && _isOn(batchId, me.id)) {
      throw const StoreRefusal(
        Refusal.clash,
        'You already have a seat on this batch. Add only your friends.',
      );
    }
    final left = peek(seatsLeftProvider(batchId));
    if (people.length > left) {
      throw StoreRefusal(
        Refusal.soldOut,
        left == 0
            ? 'This batch has just filled up.'
            : 'Only ${counted(left, 'seat is', 'seats are')} left.',
      );
    }

    final id = ids.next('bk');
    final booking = Booking(
      id: id,
      code: ids.bookingCode({for (final other in state) other.code}),
      userId: me.id,
      trekId: batch.trekId,
      batchId: batchId,
      people: [
        for (final (index, person) in people.indexed)
          person.copyWith(id: '$id-${index + 1}', name: person.name.trim()),
      ],
      extras: extras,
      fare: fareFor(batch, heads: people.length, extras: extras),
      paidWith: paidWith,
      createdAt: now,
    );
    state = [booking, ...state];
    peek(usersProvider.notifier).award(me.id, Xp.booking);

    final what = '${trek!.name}, ${shortDate(batch.start)}';
    final seats = counted(booking.heads, 'seat');
    _tell(
      me.id,
      'You are going to ${trek.name}',
      '$seats for ${shortDate(batch.start)}. Your pass is ${booking.code}.',
      Routes.pass(id),
    );
    _tell(
      batch.organiserId,
      '$seats booked on $what',
      '${me.name} paid ${rupees(booking.fare.total)} by $paidWith.',
      Routes.editBatch(batchId),
    );
    if (batch.leaderId case final leaderId?) {
      _tell(
        leaderId,
        '${me.firstName} is joining $what',
        '$seats added to your roster.',
        Routes.roster,
      );
    }
    return booking;
  }

  /// Gives up a booking and returns the refund. Trekkers cancel their own and
  /// get what [RefundPolicy] says; an organiser cancelling for them pays
  /// everything back.
  int cancel(String bookingId) {
    final me = guard.requireActive();
    final booking = _find(bookingId);
    final batch = _batch(booking.batchId);
    final isMine = booking.userId == me.id;
    if (!isMine) {
      guard.require(Permission.manageBookings);
      if (batch.organiserId != me.id) throw _notYours;
    }
    if (booking.status != BookingStatus.confirmed || batch.status != BatchStatus.open) {
      throw StoreRefusal(
        Refusal.tooLate,
        booking.isCancelled
            ? 'This booking is already cancelled.'
            : 'The trek has started, so this cannot be cancelled.',
      );
    }
    final refund = RefundPolicy.refundFor(
      booking.fare.total,
      batch.start,
      now,
      cancelledByOrganiser: !isMine,
    );
    _put(_cancelled(booking, refund));
    // Otherwise booking and cancelling in turn would be the quickest way up
    // the levels.
    if (isMine) peek(usersProvider.notifier).award(me.id, -Xp.booking);

    final what =
        '${peek(trekByIdProvider(batch.trekId))?.name ?? 'Trek'}, '
        '${shortDate(batch.start)}';
    final seats = counted(booking.heads, 'seat');
    _tell(
      booking.userId,
      'Booking cancelled: $what',
      refund == 0
          ? 'It was too close to the start for a refund.'
          : '${rupees(refund)} is on its way back to your '
                '${booking.paidWith}.',
      Routes.pass(booking.id),
    );
    if (isMine) {
      _tell(
        batch.organiserId,
        '$seats freed on $what',
        '${me.name} cancelled and gets ${rupees(refund)} back.',
        Routes.editBatch(batch.id),
      );
    }
    if (batch.leaderId case final leaderId?) {
      _tell(
        leaderId,
        '${booking.leadName} is not coming on $what',
        '$seats taken off your roster.',
        Routes.roster,
      );
    }
    return refund;
  }

  /// Ticks one person off at the trailhead. Only the batch's own leader can.
  void checkIn(String bookingId, String participantId) {
    final booking = _onMyRoster(bookingId);
    if (!booking.people.any((person) => person.id == participantId)) {
      throw const StoreRefusal(Refusal.notFound, 'That person is not on this booking.');
    }
    _setCheckedIn(booking, {...booking.checkedInIds, participantId});
  }

  /// For a tap on the wrong name.
  void undoCheckIn(String bookingId, String participantId) {
    final booking = _onMyRoster(bookingId);
    _setCheckedIn(booking, booking.checkedInIds.difference({participantId}));
  }

  /// Checks in everyone on a scanned pass. Any batch the leader runs will do
  /// unless [batchId] narrows it to one.
  CheckInResult checkInByPass(BoardingPass pass, {String? batchId}) {
    guard.require(Permission.checkInTrekkers);
    final found = state.where((booking) => booking.code == pass.code);
    if (found.isEmpty || found.first.batchId != pass.batchId) {
      return const CheckInUnknown();
    }
    final booking = found.first;
    final batch = peek(batchByIdProvider(booking.batchId));
    if (batch == null ||
        batch.leaderId != me.id ||
        batch.isOver ||
        (batchId != null && batchId != batch.id)) {
      return CheckInWrongBatch(batch);
    }
    if (booking.isCancelled) return CheckInCancelled(booking);
    if (booking.everyoneIn) return CheckInAlreadyIn(booking);
    return CheckInOk(_setCheckedIn(booking, {for (final person in booking.people) person.id}));
  }

  // For the store's own use, unchecked.

  /// Cancels every booking on a batch its organiser called off.
  void refundAll(Batch batch, String reason) {
    final trek = peek(trekByIdProvider(batch.trekId))?.name ?? 'Your trek';
    for (final booking in peek(batchBookingsProvider(batch.id))) {
      if (booking.isCancelled) continue;
      final refund = RefundPolicy.refundFor(
        booking.fare.total,
        batch.start,
        now,
        cancelledByOrganiser: true,
      );
      _put(_cancelled(booking, refund));
      _tell(
        booking.userId,
        '$trek on ${shortDate(batch.start)} is called off',
        [if (reason.isNotEmpty) reason, 'You get all ${rupees(refund)} back.'].join(' '),
        Routes.pass(booking.id),
      );
    }
  }

  /// Closes every booking on a finished batch and stamps the passports of the
  /// people who were there.
  void completeAll(Batch batch) {
    final walked = {?batch.leaderId};
    for (final booking in peek(batchBookingsProvider(batch.id))) {
      if (booking.isCancelled) continue;
      _put(booking.copyWith(status: BookingStatus.completed));
      final self = booking.people.where((person) => person.isSelf);
      if (self.isNotEmpty && booking.checkedInIds.contains(self.first.id)) {
        walked.add(booking.userId);
      }
    }
    final journal = peek(journalProvider.notifier);
    for (final userId in walked) {
      journal.stampFor(userId, batch);
    }
  }

  // Small jobs

  static const _notYours = StoreRefusal(Refusal.notYours, 'That booking is not yours to change.');

  Booking _find(String id) =>
      peek(bookingByIdProvider(id)) ??
      (throw const StoreRefusal(Refusal.notFound, 'That booking is gone.'));

  Batch _batch(String id) =>
      peek(batchByIdProvider(id)) ??
      (throw const StoreRefusal(Refusal.notFound, 'That batch is gone.'));

  bool _isOn(String batchId, String userId) => state.any(
    (booking) =>
        booking.batchId == batchId &&
        booking.userId == userId &&
        !booking.isCancelled &&
        booking.people.any((person) => person.isSelf),
  );

  Booking _onMyRoster(String bookingId) {
    guard.require(Permission.checkInTrekkers);
    final booking = _find(bookingId);
    final batch = _batch(booking.batchId);
    if (batch.leaderId != me.id) throw _notYours;
    if (booking.isCancelled || batch.isOver) {
      throw const StoreRefusal(Refusal.tooLate, 'This booking is closed.');
    }
    return booking;
  }

  Booking _setCheckedIn(Booking booking, Set<String> present) {
    final ticked = booking.copyWith(checkedInIds: present);
    final after = ticked.copyWith(
      status: ticked.everyoneIn ? BookingStatus.checkedIn : BookingStatus.confirmed,
    );
    _put(after);
    if (after.everyoneIn && !booking.everyoneIn) {
      _tell(
        booking.userId,
        'You are checked in',
        '${me.firstName} has everyone on ${booking.code} on the roster. '
            'Have a good walk.',
        Routes.pass(booking.id),
      );
    }
    return after;
  }

  Booking _cancelled(Booking booking, int refund) =>
      booking.copyWith(status: BookingStatus.cancelled, cancelledAt: now, refundInr: refund);

  void _put(Booking booking) =>
      state = [for (final other in state) other.id == booking.id ? booking : other];

  void _tell(String userId, String title, String body, String route) =>
      peek(noticesProvider.notifier)
          .send(to: userId, kind: NoticeKind.booking, title: title, body: body, route: route);
}
