import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/fares.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';

import '../domain/sample.dart';
import 'phone.dart';

void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  List<String> noticesOf(String userId) {
    phone.as(userId);
    return [for (final notice in phone.read(myNoticesProvider)) notice.title];
  }

  group('booking', () {
    test('reaches everyone who has to know', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      phone.as(DemoAccounts.member);
      final xp = phone.read(currentUserProvider)!.xp;
      final booking = phone.book(batch, friends: 2, extras: const Extras(transport: true));

      expect(booking.code, matches(r'^TRK-[A-HJ-NP-Z2-9]{5}$'));
      expect(booking.fare.total, fareFor(batch, heads: 3, extras: booking.extras).total);
      expect(booking.people.map((person) => person.id).toSet(), hasLength(3));
      expect(phone.read(seatsLeftProvider(batch.id)), 7);
      expect(phone.read(currentUserProvider)!.xp, xp + Xp.booking);
      expect(phone.read(myBookingsProvider), contains(booking));

      expect(noticesOf(DemoAccounts.member).first, 'You are going to Test Ridge');
      expect(noticesOf(DemoAccounts.organiser).first, startsWith('3 seats booked on Test Ridge'));
      expect(noticesOf(leader.id).first, startsWith('Ananya is joining Test Ridge'));
      phone.as(leader.id);
      expect(phone.read(rosterProvider(batch.id)).map((entry) => entry.participant.name), [
        'Ananya Deshmukh',
        'Friend 1',
        'Friend 2',
      ]);
    });

    test('never sells more seats than there are', () {
      final batch = phone.openBatch(capacity: 6, offlineSeats: 2);
      expect(phone.read(seatsLeftProvider(batch.id)), 4);

      phone.join('Zara Ansari');
      expect(() => phone.book(batch, friends: 4), refuses(Refusal.soldOut));
      phone.book(batch, friends: 2);
      expect(phone.read(seatsLeftProvider(batch.id)), 1);

      phone.join('Imran Sheikh');
      expect(() => phone.book(batch, friends: 1), refuses(Refusal.soldOut));
      phone.book(batch);
      expect(phone.read(seatsLeftProvider(batch.id)), 0);

      phone.join('Too Late');
      expect(() => phone.book(batch), refuses(Refusal.soldOut));
      expect(phone.read(headsProvider(batch.id)), 4);
    });

    test('gives the last seat to one of two people who tap together', () async {
      final batch = phone.openBatch(capacity: 1);
      phone.as(DemoAccounts.member);
      Future<Object> attempt() async {
        try {
          return phone.book(batch, self: false, friends: 1);
        } on StoreRefusal catch (refusal) {
          return refusal.reason;
        }
      }

      final outcomes = await Future.wait([attempt(), attempt(), attempt()]);
      expect(outcomes.whereType<Booking>(), hasLength(1));
      expect(outcomes.whereType<Refusal>(), everyElement(Refusal.soldOut));
      expect(phone.read(headsProvider(batch.id)), 1);
    });

    test('puts one person on a batch only once', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final booking = phone.book(batch);
      expect(() => phone.book(batch), refuses(Refusal.clash));
      phone.book(batch, self: false, friends: 1);
      phone.read(bookingsProvider.notifier).cancel(booking.id);
      phone.book(batch);
      expect(phone.read(headsProvider(batch.id)), 2);
    });

    test('wants a name for every seat', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final bookings = phone.read(bookingsProvider.notifier);
      for (final people in const [
        <Participant>[],
        [Participant(name: 'Zara', age: 30), Participant(name: '  ', age: 30)],
      ]) {
        expect(() => bookings.book(batchId: batch.id, people: people), refuses(Refusal.invalid));
      }
    });

    test('stops on the day before the start, and when the batch or the trek goes away', () {
      final batch = phone.openBatch(inDays: 3);
      final member = phone.join('Zara Ansari');
      phone.now = phone.now.plusDays(3);
      expect(() => phone.book(batch), refuses(Refusal.tooLate));
      phone.now = phone.now.plusDays(-1);
      phone.book(batch, self: false, friends: 1);

      phone.as(DemoAccounts.organiser);
      phone.read(treksProvider.notifier).setPaused(batch.trekId, true);
      phone.as(member.id);
      expect(() => phone.book(batch), refuses(Refusal.tooLate));

      phone.as(DemoAccounts.organiser);
      phone.read(treksProvider.notifier).setPaused(batch.trekId, false);
      phone.read(batchesProvider.notifier).cancel(batch.id);
      phone.as(member.id);
      expect(() => phone.book(batch), refuses(Refusal.tooLate));
      expect(
        () => phone.read(bookingsProvider.notifier).book(batchId: 'none', people: const []),
        refuses(Refusal.notFound),
      );
    });

    test('never costs more than they have just read', () {
      final batch = phone.openBatch(priceInr: 5000);
      final read = fareFor(batch, heads: 2, extras: const Extras()).total;
      void price(int inr) {
        phone.as(DemoAccounts.organiser);
        phone.read(batchesProvider.notifier).update(batch.id, priceInr: inr);
        phone.as(DemoAccounts.member);
      }

      // The organiser raises it while they slide to pay.
      price(6000);
      expect(() => phone.book(batch, friends: 1, promisedInr: read), refuses(Refusal.changed));
      expect(phone.read(myBookingsProvider).where((b) => b.batchId == batch.id), isEmpty);
      expect(phone.read(seatsLeftProvider(batch.id)), batch.capacity);

      // Nobody minds when it is less.
      price(4000);
      final booking = phone.book(batch, friends: 1, promisedInr: read);
      expect(booking.fare.total, lessThan(read));
    });

    test('can be switched off by the admin', () {
      final batch = phone.openBatch();
      phone.as(DemoAccounts.admin);
      phone.read(flagsProvider.notifier).set(const AppFlags(bookingOpen: false));
      phone.as(DemoAccounts.member);
      expect(() => phone.book(batch), refuses(Refusal.switchedOff));
    });
  });

  group('cancelling', () {
    test('refunds by how long is left, frees the seats and takes the XP back', () {
      for (final (days, percent) in const [(40, 95), (20, 70), (10, 40), (3, 0)]) {
        final phone = Phone();
        final batch = phone.openBatch(inDays: days);
        phone.as(DemoAccounts.member);
        final xp = phone.read(currentUserProvider)!.xp;
        final booking = phone.book(batch, friends: 1);
        final refund = phone.read(bookingsProvider.notifier).cancel(booking.id);

        expect(refund, booking.fare.total * percent ~/ 100, reason: '$days days ahead');
        final after = phone.read(bookingByIdProvider(booking.id))!;
        expect(after.status, BookingStatus.cancelled);
        expect(after.refundInr, refund);
        expect(after.cancelledAt, phone.now);
        expect(phone.read(seatsLeftProvider(batch.id)), batch.capacity);
        expect(phone.read(currentUserProvider)!.xp, xp);
        expect(
          () => phone.read(bookingsProvider.notifier).cancel(booking.id),
          refuses(Refusal.tooLate),
        );
      }
    });

    test('is for the person who booked and the organiser, who pays everything back', () {
      final batch = phone.openBatch(inDays: 3);
      phone.as(DemoAccounts.member);
      final booking = phone.book(batch);
      final bookings = phone.read(bookingsProvider.notifier);

      phone.join('Nosy Member');
      expect(() => bookings.cancel(booking.id), isDenied);
      phone.join('Other Organiser', role: Role.organiser);
      expect(() => bookings.cancel(booking.id), refuses(Refusal.notYours));

      phone.as(DemoAccounts.organiser);
      expect(bookings.cancel(booking.id), booking.fare.total);
      expect(noticesOf(DemoAccounts.member).first, startsWith('Booking cancelled'));
    });

    test('never gives back less than they have just read', () {
      final batch = phone.openBatch(inDays: 30);
      phone.as(DemoAccounts.member);
      final booking = phone.book(batch, friends: 1);
      final bookings = phone.read(bookingsProvider.notifier);
      final all = booking.fare.total * 95 ~/ 100, one = booking.fare.shareOf(2).total * 95 ~/ 100;

      // Midnight passes while the question is open.
      phone.now = phone.now.plusDays(1);
      expect(() => bookings.cancel(booking.id, promisedInr: all), refuses(Refusal.changed));
      expect(
        () => bookings.giveUpSeat(booking.id, booking.people.last.id, promisedInr: one),
        refuses(Refusal.changed),
      );
      expect(phone.read(bookingByIdProvider(booking.id)), booking);

      // Then the batch gets a new date, and all of it comes back.
      phone.as(DemoAccounts.organiser);
      phone.read(batchesProvider.notifier).update(batch.id, start: batch.start.plusDays(7));
      phone.as(DemoAccounts.member);
      expect(bookings.cancel(booking.id, promisedInr: all), booking.fare.total);
    });

    test('is over once the batch has left', () {
      final batch = phone.openBatch(inDays: 1);
      phone.as(DemoAccounts.member);
      final booking = phone.book(batch);
      phone.now = phone.now.plusDays(1);
      phone.as(DemoAccounts.organiser);
      phone.read(batchesProvider.notifier).setStatus(batch.id, BatchStatus.onTrail);
      phone.as(DemoAccounts.member);
      expect(
        () => phone.read(bookingsProvider.notifier).cancel(booking.id),
        refuses(Refusal.tooLate),
      );
    });
  });

  group('checking in', () {
    late AppUser leader;
    late Batch batch;
    late Booking booking;
    late BookingsNotifier bookings;

    setUp(() {
      leader = phone.join('Bikram Rai', role: Role.leader);
      batch = phone.openBatch(leaderId: leader.id);
      phone.as(DemoAccounts.member);
      booking = phone.book(batch, friends: 1);
      bookings = phone.read(bookingsProvider.notifier);
    });

    Booking now() => phone.read(bookingByIdProvider(booking.id))!;
    BoardingPass pass() => BoardingPass.tryParse(BoardingPass.of(booking, batch).encode())!;

    test('one by one, until everyone is in', () {
      phone.as(leader.id);
      bookings.checkIn(booking.id, booking.people.first.id);
      expect(now().status, BookingStatus.confirmed);
      expect(phone.read(rosterProvider(batch.id)).where((entry) => entry.checkedIn), hasLength(1));

      bookings.checkIn(booking.id, booking.people.last.id);
      expect(now().status, BookingStatus.checkedIn);

      bookings.undoCheckIn(booking.id, booking.people.last.id);
      expect(now().status, BookingStatus.confirmed);
      expect(() => bookings.checkIn(booking.id, 'stranger'), refuses(Refusal.notFound));
      expect(noticesOf(DemoAccounts.member).first, 'You are checked in');
    });

    test('with a pass, which works once', () {
      phone.as(leader.id);
      final result = bookings.checkInByPass(pass(), batchId: batch.id);
      expect(result, isA<CheckInOk>().having((ok) => ok.booking.everyoneIn, 'everyone in', isTrue));
      expect(now().status, BookingStatus.checkedIn);
      expect(bookings.checkInByPass(pass()), isA<CheckInAlreadyIn>());
    });

    test('only by the leader of that batch', () {
      phone.join('Other Leader', role: Role.leader);
      expect(
        () => bookings.checkIn(booking.id, booking.people.first.id),
        refuses(Refusal.notYours),
      );
      expect(
        bookings.checkInByPass(pass()),
        isA<CheckInWrongBatch>().having((wrong) => wrong.batch?.id, 'batch', batch.id),
      );
      expect(now().checkedInIds, isEmpty);

      phone.as(leader.id);
      expect(bookings.checkInByPass(pass(), batchId: 'another-batch'), isA<CheckInWrongBatch>());
    });

    test('not for a cancelled booking or a pass nobody knows', () {
      phone.as(DemoAccounts.member);
      bookings.cancel(booking.id);
      phone.as(leader.id);
      expect(bookings.checkInByPass(pass()), isA<CheckInCancelled>());
      expect(() => bookings.checkIn(booking.id, booking.people.first.id), refuses(Refusal.tooLate));

      BoardingPass forged({String? code, String? batchId}) => BoardingPass(
        code: code ?? booking.code,
        batchId: batchId ?? batch.id,
        trekId: batch.trekId,
        start: batch.start,
        heads: 2,
        leadName: 'A',
      );
      expect(bookings.checkInByPass(forged(code: 'TRK-ZZZZZ')), isA<CheckInUnknown>());
      expect(bookings.checkInByPass(forged(batchId: 'another-batch')), isA<CheckInUnknown>());
    });
  });

  test('a closed trek takes no bookings, whatever is on sale', () {
    final trek = phone.listTrek(ridge.copyWith(avoidMonths: const []));
    final batch = phone.openBatch(trek: trek);
    expect(phone.read(openBatchesForProvider(trek.id)), [batch]);

    phone.read(treksProvider.notifier).put(trek.copyWith(access: Access.closed));
    phone.as(DemoAccounts.member);
    expect(() => phone.book(batch), refuses(Refusal.trekClosed));
    expect(phone.read(openBatchesForProvider(trek.id)), isEmpty);
    expect(phone.read(trekByIdProvider(trek.id))!.isInSeason(5), isTrue);
  });

  test('the next trip is the one being walked, then the one after it', () {
    final first = phone.openBatch(inDays: 2);
    final second = phone.openBatch(inDays: 20);
    phone.join('Zara Ansari');
    expect(phone.read(nextTripProvider), isNull);
    phone.book(second);
    final soon = phone.book(first);
    expect(phone.read(nextTripProvider)!.booking.id, soon.id);
    expect(phone.read(nextTripProvider)!.daysToGo(phone.now), 2);

    phone.read(bookingsProvider.notifier).cancel(soon.id);
    expect(phone.read(nextTripProvider)!.batch.id, second.id);
  });
}
