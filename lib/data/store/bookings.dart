import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../fares.dart';
import '../seed/seeder.dart';
import 'batches.dart';
import 'booking_news.dart';
import 'check_in_result.dart';
import 'guard.dart';
import 'journal.dart';
import 'persisted_notifier.dart';
import 'seat_rules.dart';
import 'settings.dart';
import 'treks.dart';
import 'trips.dart';
import 'users.dart';
import 'world.dart';

export 'check_in_result.dart';
export 'seat_rules.dart';
export 'trips.dart';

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
  ///
  /// The same name and age twice on one batch is most likely the same person,
  /// so that needs [sureOfNames]. Nobody pays more than [promisedInr], the price
  /// they have just read.
  Booking book({
    required String batchId,
    required List<Participant> people,
    Extras extras = const Extras(),
    String paidWith = 'UPI',
    bool sureOfNames = false,
    int? promisedInr,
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
    if (!peek(isLookedAfterProvider(batchId))) {
      throw const StoreRefusal(Refusal.tooLate, 'Its organiser is not selling seats right now.');
    }
    checkPeople(people);
    if (people.any((person) => person.isSelf)) _checkOwnSeat(batch);
    final left = peek(seatsLeftProvider(batchId));
    if (people.length > left) {
      throw StoreRefusal(
        Refusal.soldOut,
        left == 0
            ? 'This batch has just filled up.'
            : 'Only ${counted(left, 'seat is', 'seats are')} left.',
      );
    }
    if (!sureOfNames) checkNames(people, peek(myPeopleOnProvider(batchId)));
    final fare = fareFor(batch, heads: people.length, extras: extras);
    if (fare.total > (promisedInr ?? fare.total)) {
      throw const StoreRefusal(Refusal.changed, 'The price has just gone up.');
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
      fare: fare,
      paidWith: paidWith,
      createdAt: now,
    );
    state = [booking, ...state];
    peek(usersProvider.notifier).award(me.id, Xp.booking);

    BookingNews(this, batch).booked(booking);
    return booking;
  }

  /// Gives up a booking and returns the refund. Trekkers cancel their own and
  /// get what [RefundPolicy] says, which is everything for some days after the
  /// organiser moved the trip, and everything while there is no organiser to
  /// run it; an organiser cancelling for them pays everything back.
  ///
  /// A paused account may still give up its own: the money is theirs, and it
  /// harms nobody.
  ///
  /// [reason] is what an organiser tells the people who booked. [promisedInr] is
  /// what comes back in the words the one who cancels has just read.
  int cancel(String bookingId, {String reason = '', int? promisedInr}) {
    final me = guard.requireUser();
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
    final refund = _refundOf(booking.fare, batch, byOrganiser: !isMine, moved: booking.moved);
    _checkPromise(promisedInr, refund);
    final why = isMine ? _whyAllBack(batch) : reason;
    final gone = _put(_cancelled(booking, refund, reason: why));
    // Otherwise booking and cancelling in turn would be the quickest way up
    // the levels.
    if (isMine) peek(usersProvider.notifier).award(me.id, -Xp.booking);
    BookingNews(this, batch).cancelled(gone);
    return refund;
  }

  /// Gives up the seat of one person and returns the refund: [RefundPolicy] on
  /// their share of the fare. The others keep their seats, the extras and the
  /// price they paid. Whoever is last on a booking cancels all of it.
  int giveUpSeat(String bookingId, String participantId, {int? promisedInr}) {
    guard.requireUser();
    final (booking, batch) = _stillOpen(bookingId);
    final person = _seatOn(booking, participantId);
    if (booking.heads == 1) return cancel(bookingId, promisedInr: promisedInr);

    final staying = [
      for (final other in booking.people)
        if (other.id != person.id) other,
    ];
    checkPeople(staying);
    final share = booking.fare.shareOf(booking.heads);
    final refund = _refundOf(share, batch, moved: booking.moved);
    _checkPromise(promisedInr, refund);
    final seat = FormerSeat(person: person.nameOnly, at: now, fare: share, refundInr: refund);
    final after = booking.copyWith(
      people: staying,
      fare: booking.fare - share,
      former: [...booking.former, seat],
    );
    // The leader may have ticked everyone else already.
    _put(after.everyoneIn ? after.copyWith(status: BookingStatus.checkedIn) : after);
    BookingNews(this, batch).seatGivenUp(after, seat);
    return refund;
  }

  /// Puts [next] on the seat of somebody who cannot come: a friend, or whoever
  /// booked when they had no seat. Nothing is paid and nothing comes back; the
  /// pass keeps its code.
  void replacePerson(
    String bookingId,
    String participantId,
    Participant next, {
    bool sureOfNames = false,
  }) {
    guard.requireActive();
    final (booking, batch) = _stillOpen(bookingId);
    final person = _seatOn(booking, participantId);
    if (next.isSelf) _checkOwnSeat(batch);
    final comer = next.copyWith(
      // A number nobody on this booking has had: bills may still name whoever
      // had the seat before.
      id: '${booking.id}-${booking.people.length + booking.former.length + 1}',
      name: next.name.trim(),
    );
    final people = [for (final other in booking.people) other.id == person.id ? comer : other];
    checkPeople(people);
    if (!sureOfNames) checkNames([comer], peek(myPeopleOnProvider(batch.id)));
    final seat = FormerSeat(person: person.nameOnly, at: now, takenBy: comer.name);
    final after = _put(booking.copyWith(people: people, former: [...booking.former, seat]));
    BookingNews(this, batch).personReplaced(after, seat);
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
    for (final booking in peek(batchBookingsProvider(batch.id))) {
      if (booking.isCancelled) continue;
      final refund = _refundOf(booking.fare, batch, byOrganiser: true);
      BookingNews(this, batch).calledOff(_put(_cancelled(booking, refund, reason: reason)));
    }
  }

  /// Notes on every booking that its organiser has changed the days from what
  /// they were [before]. Whoever booked may leave with everything for a while.
  void moveAll(Batch before, Batch after, String reason) {
    final moved = TripMove(
      start: before.start,
      days: before.days,
      reason: reason.trim(),
      freeUntil: RefundPolicy.freeUntil(after.start, now),
    );
    for (final booking in peek(batchBookingsProvider(after.id))) {
      if (booking.isCancelled) continue;
      _put(
        before.start.isSameDay(after.start)
            ? booking.copyWith(moved: moved)
            // Nobody has turned up yet for a day that is still to come.
            : booking.copyWith(
                moved: moved,
                status: BookingStatus.confirmed,
                checkedInIds: const {},
              ),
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

  /// Refuses a seat for the signed-in person where they need none.
  void _checkOwnSeat(Batch batch) {
    if (batch.leaderId == me.id) {
      throw const StoreRefusal(
        Refusal.clash,
        'You lead this batch, so you need no seat. Add only your friends.',
      );
    }
    if (_isOn(batch.id, me.id)) {
      throw const StoreRefusal(
        Refusal.clash,
        'You already have a seat on this batch. Add only your friends.',
      );
    }
  }

  /// One of your own bookings that can still be changed, with its batch.
  (Booking, Batch) _stillOpen(String bookingId) {
    final booking = _find(bookingId);
    if (booking.userId != me.id) throw _notYours;
    final batch = _batch(booking.batchId);
    if (booking.status != BookingStatus.confirmed || batch.status != BatchStatus.open) {
      throw StoreRefusal(
        Refusal.tooLate,
        booking.isCancelled
            ? 'This booking is cancelled.'
            : 'The trek has started, so the names stay as they are.',
      );
    }
    return (booking, batch);
  }

  /// Somebody on [booking] who has not reported to the leader yet.
  Participant _seatOn(Booking booking, String participantId) {
    final person = booking.people.where((person) => person.id == participantId).firstOrNull;
    if (person == null) {
      throw const StoreRefusal(Refusal.notFound, 'That person is not on this booking.');
    }
    if (booking.checkedInIds.contains(person.id)) {
      throw StoreRefusal(Refusal.tooLate, 'The leader has already checked ${person.name} in.');
    }
    return person;
  }

  /// What comes back of [paid] when its seats are given up today.
  int _refundOf(Fare paid, Batch batch, {bool byOrganiser = false, TripMove? moved}) =>
      RefundPolicy.refundFor(
        paid.total,
        batch.start,
        now,
        cancelledByOrganiser: byOrganiser,
        noOrganiser: peek(isLeftAloneProvider(batch.id)),
        freeUntil: moved?.freeUntil,
      );

  /// Nobody gets less back than they have just read. A new day may have begun
  /// since, and with it the next step of the rule.
  void _checkPromise(int? promisedInr, int refund) {
    if (refund >= (promisedInr ?? 0)) return;
    throw const StoreRefusal(
      Refusal.changed,
      'A new day has begun, and less comes back now. Look again before you decide.',
    );
  }

  /// Kept with the booking: once the organiser is back, nothing else says why
  /// so much came back.
  String _whyAllBack(Batch batch) {
    if (!peek(isLeftAloneProvider(batch.id))) return '';
    final organiser = peek(userByIdProvider(batch.organiserId));
    return '${organiser?.company ?? organiser?.name ?? 'The organiser'} had stopped selling seats, '
        'so all of it came back.';
  }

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
      BookingNews(this, _batch(booking.batchId)).allIn(after);
    }
    return after;
  }

  Booking _cancelled(Booking booking, int refund, {String reason = ''}) => booking.copyWith(
    status: BookingStatus.cancelled,
    cancelledAt: now,
    cancelledById: me.id,
    cancelReason: reason.trim(),
    refundInr: refund,
  );

  Booking _put(Booking booking) {
    state = [for (final other in state) other.id == booking.id ? booking : other];
    return booking;
  }
}
