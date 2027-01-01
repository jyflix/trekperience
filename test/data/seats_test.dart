import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/fares.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/revenue.dart';
import 'package:trekperience/data/store/roster.dart';

import 'phone.dart';

/// Changing who goes on a booking that is already paid for, and everything that
/// has to agree with it afterwards.
void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  BookingsNotifier bookings() => phone.read(bookingsProvider.notifier);
  Booking now(Booking booking) => phone.read(bookingByIdProvider(booking.id))!;
  Iterable<String> roster(Batch batch, String leaderId) {
    phone.as(leaderId);
    return phone.read(rosterProvider(batch.id)).map((entry) => entry.participant.name);
  }

  Notice newsOf(String userId) {
    phone.as(userId);
    return phone.read(myNoticesProvider).first;
  }

  group('giving up one seat', () {
    test('refunds its share, frees it, and tells the organiser and the leader', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 20, leaderId: leader.id);
      final zara = phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 3, extras: const Extras(transport: true));
      final paid = booking.fare;
      final share = paid.shareOf(4);
      // The policy for the whole booking, on a quarter of it.
      final due = RefundPolicy.refundFor(share.total, batch.start, phone.now);
      expect(due, inExclusiveRange(0, share.total));

      expect(bookings().giveUpSeat(booking.id, booking.people[2].id), due);

      final after = now(booking);
      expect(after.people.map((person) => person.name), ['Zara Ansari', 'Friend 1', 'Friend 3']);
      expect(after.code, booking.code);
      expect(after.status, BookingStatus.confirmed);
      // Nobody else pays more because one stays at home.
      expect(after.fare.total, paid.total - share.total);
      expect(after.fare.discount, paid.discount - share.discount);
      expect(after.paidInr, paid.total);
      expect(after.returnedInr, due);
      expect(phone.read(seatsLeftProvider(batch.id)), 7);
      expect(phone.read(headsProvider(batch.id)), 3);

      expect(newsOf(zara.id).body, contains('3 seats stay booked'));
      expect(newsOf(DemoAccounts.organiser).title, startsWith('1 seat freed on'));
      expect(newsOf(leader.id).title, startsWith('Friend 2 is not coming'));
      expect(roster(batch, leader.id), ['Friend 1', 'Friend 3', 'Zara Ansari']);
    });

    test('keeps the books level: what came in is what stays and what went back', () {
      final batch = phone.openBatch(inDays: 20);
      phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);
      final net = booking.fare.total - booking.fare.gst;
      expect(takingsOf(booking), net);

      final refund = bookings().giveUpSeat(booking.id, booking.people.last.id);
      final after = now(booking);
      final kept = keptOfGivenUp(after);
      expect(kept, greaterThan(0));
      expect(takingsOf(after), after.fare.total - after.fare.gst + kept);
      expect(takingsOf(after), lessThan(net));

      // Then the rest goes too.
      final last = bookings().cancel(booking.id);
      expect(now(booking).returnedInr, refund + last);
      expect(now(booking).paidInr, booking.fare.total);
    });

    test('comes to the sums done by hand, on every step', () {
      // 2 x 10,000, a mule for 4 days at 350 and the jeep at 1,200 each, 5% GST.
      const extras = Extras(offloading: true, transport: true);
      const paid = 26460, share = 13230;
      for (final (days, back, backForOne) in [
        (40, 25137, 12568),
        (20, 18522, 9261),
        (10, 10584, 5292),
        (3, 0, 0),
      ]) {
        final batch = phone.openBatch(inDays: days);
        phone.join('Zara Ansari');
        final both = phone.book(batch, friends: 1, extras: extras);
        expect((both.fare.total, both.paidInr), (paid, paid));
        expect(bookings().cancel(both.id), back);
        // A rupee that is not half a rupee goes missing nowhere.
        final again = phone.book(batch, friends: 1, extras: extras);
        expect(bookings().giveUpSeat(again.id, again.people.last.id), backForOne);
        expect((now(again).fare.total, now(again).paidInr), (share, paid));
        expect(now(again).returnedInr, backForOne);
        expect(bookings().cancel(again.id), backForOne);
        expect(now(again).returnedInr, 2 * backForOne);
      }
    });

    test('and then the batch called off brings back what was paid, to the rupee', () {
      final batch = phone.openBatch(inDays: 3);
      phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 2);
      bookings().giveUpSeat(booking.id, booking.people.last.id);
      phone.as(DemoAccounts.organiser);
      phone.read(batchesProvider.notifier).update(batch.id, priceInr: 20000);
      // A new price is for whoever books from now on.
      expect(now(booking).fare.total, 21000);
      phone.read(batchesProvider.notifier).cancel(batch.id);
      expect(now(booking).refundInr, 21000);
      // The seat given up too late stays with the organiser, without the GST.
      expect(now(booking).returnedInr, 21000);
      expect(takingsOf(now(booking)), 10000);
    });

    test('gives everything back to nobody who waits until the last week', () {
      final batch = phone.openBatch(inDays: 2);
      phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);
      expect(
        bookings().giveUpSeat(booking.id, booking.people.last.id),
        RefundPolicy.refundFor(booking.fare.shareOf(2).total, batch.start, phone.now),
      );
    });

    test('of the last person cancels the booking', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final booking = phone.book(batch);
      bookings().giveUpSeat(booking.id, booking.people.single.id);
      expect(now(booking).isCancelled, isTrue);
      expect(now(booking).people, hasLength(1));
    });

    test('leaves nobody under 18 to go alone', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final booking = bookings().book(
        batchId: batch.id,
        people: const [
          Participant(name: 'Zara Ansari', age: 40, isSelf: true),
          Participant(name: 'Ira Ansari', age: 12),
        ],
      );
      expect(
        () => bookings().giveUpSeat(booking.id, booking.people.first.id),
        refuses(Refusal.invalid),
      );
    });

    test('is for the person who booked, until the leader has ticked that name', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
      final zara = phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);
      final friend = booking.people.last;
      phone.as(DemoAccounts.member);
      expect(() => bookings().giveUpSeat(booking.id, friend.id), refuses(Refusal.notYours));

      phone.as(leader.id);
      bookings().checkIn(booking.id, friend.id);
      phone.as(zara.id);
      expect(() => bookings().giveUpSeat(booking.id, friend.id), refuses(Refusal.tooLate));

      // Without the one who is still missing everybody is there.
      bookings().giveUpSeat(booking.id, booking.people.first.id);
      expect(now(booking).status, BookingStatus.checkedIn);
      expect(phone.read(nextTripProvider), isNull);
    });
  });

  group('another person on the same seat', () {
    test('costs nothing, and the leader has the new name', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      final zara = phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);

      const kabir = Participant(name: ' Kabir Shah ', age: 33, bloodGroup: 'B+');
      bookings().replacePerson(booking.id, booking.people.last.id, kabir);

      final after = now(booking);
      expect(after.people.map((person) => person.name), ['Zara Ansari', 'Kabir Shah']);
      expect(after.people.last.bloodGroup, 'B+');
      expect({for (final person in after.everyoneEver) person.id}, hasLength(3));
      expect(after.fare, same(booking.fare));
      expect(after.returnedInr, 0);
      expect(phone.read(seatsLeftProvider(batch.id)), 8);
      expect(newsOf(zara.id).body, contains('Kabir Shah comes instead of Friend 1'));
      expect(newsOf(DemoAccounts.organiser).body, contains('Kabir Shah'));
      expect(newsOf(leader.id).body, contains('Kabir Shah'));
      expect(roster(batch, leader.id), ['Kabir Shah', 'Zara Ansari']);
    });

    test('may take the seat of whoever booked, who then goes nowhere', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);
      expect(phone.read(nextTripProvider), isNotNull);
      bookings().replacePerson(
        booking.id,
        booking.people.first.id,
        const Participant(name: 'Kabir Shah', age: 33),
      );
      expect(now(booking).bookerGoes, isFalse);
      expect(phone.read(nextTripProvider), isNull);
      expect(phone.read(myTripsProvider), hasLength(1));
    });

    test('may go to whoever booked, if they need one', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      final zara = phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 2, self: false);
      void take(Booking on, int seat, AppUser who) => bookings().replacePerson(
        on.id,
        now(on).people[seat].id,
        Participant(name: who.name, age: 40, isSelf: true),
      );
      take(booking, 0, zara);
      expect(now(booking).bookerGoes, isTrue);
      expect(phone.read(nextTripProvider)!.booking.id, booking.id);
      // Once is enough, and a leader needs none.
      expect(() => take(booking, 1, zara), refuses(Refusal.clash));
      phone.as(leader.id);
      final brought = phone.book(batch, friends: 1, self: false);
      expect(() => take(brought, 0, leader), refuses(Refusal.clash));
    });

    test('is not somebody who is going already, unless that is meant', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 2);
      const again = Participant(name: 'friend 2', age: 30);
      void replace({bool sure = false}) =>
          bookings().replacePerson(booking.id, booking.people[1].id, again, sureOfNames: sure);
      expect(replace, refuses(Refusal.clash));
      replace(sure: true);
      expect(now(booking).heads, 3);
    });
  });

  test('shared bills keep everybody who was in them, after a restart too', () async {
    final batch = phone.openBatch();
    phone.join('Zara Ansari');
    final booking = phone.book(batch, friends: 2);
    final [zara, one, two] = [for (final person in booking.people) person.id];
    phone
        .read(expensesProvider.notifier)
        .add(
          groupId: booking.id,
          title: 'Jeep',
          amountInr: 900,
          paidBy: one,
          among: [zara, one, two],
        );
    bookings().giveUpSeat(booking.id, one);
    await phone.restart();

    final after = now(booking);
    expect(after.former.single.person.name, 'Friend 1');
    expect(after.former.single.refundInr, greaterThan(0));
    final bills = phone.read(expensesForProvider(booking.id));
    expect(bills.single.paidBy, one);
    expect(balances(bills, [for (final person in after.everyoneEver) person.id])[one], 600);
  });

  test('health and a contact of a companion are kept with their seat only', () {
    final batch = phone.openBatch();
    phone.join('Zara Ansari');
    final booking = bookings().book(
      batchId: batch.id,
      people: const [
        Participant(name: 'Zara Ansari', age: 40, isSelf: true),
        Participant(
          name: 'Ira Ansari',
          age: 12,
          healthNote: 'Travel sickness.',
          emergency: EmergencyContact(name: 'Sana', phone: '+91 90000 00000', relation: 'Aunt'),
        ),
      ],
    );
    final read = Booking.fromJson(booking.toJson()).people.last;
    expect(read.healthNote, 'Travel sickness.');
    expect(read.emergency!.name, 'Sana');

    bookings().giveUpSeat(booking.id, booking.people.last.id);
    final gone = now(booking).former.single.person;
    expect(gone.name, 'Ira Ansari');
    expect(gone.healthNote, isEmpty);
    expect(gone.emergency, isNull);
  });

  test('a booking keeps who cancelled it and why', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    final zara = phone.join('Zara Ansari');
    final own = phone.book(batch);
    bookings().cancel(own.id);
    expect(now(own).cancelledByOther, isFalse);

    final other = phone.book(batch, friends: 1);
    phone.as(DemoAccounts.organiser);
    bookings().cancel(other.id, reason: 'The lodge has lost two rooms');
    final read = Booking.fromJson(now(other).toJson());
    expect(read.cancelledByOther, isTrue);
    expect(read.cancelledById, DemoAccounts.organiser);
    expect(read.cancelReason, 'The lodge has lost two rooms');
    final news = newsOf(zara.id).body;
    expect(news, contains('cancelled it. The lodge has lost two rooms. '));
    expect(news, contains('${other.fare.total ~/ 1000}'));
    expect(newsOf(leader.id).body, contains('cancelled the booking'));
  });

  test('whoever books only for others is not going themselves', () {
    final batch = phone.openBatch();
    final zara = phone.join('Zara Ansari');
    final booking = phone.book(batch, friends: 2, self: false);
    expect(phone.read(nextTripProvider), isNull);
    expect(phone.read(myTripsProvider).single.booking.id, booking.id);
    expect(newsOf(zara.id).title, 'Booked for others: Test Ridge');
  });

  test('a leader takes no seat on their own batch, but may bring friends', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    phone.as(leader.id);
    expect(() => phone.book(batch), refuses(Refusal.clash));
    final booking = phone.book(batch, friends: 1, self: false);
    expect(booking.fare.total, fareFor(batch, heads: 1, extras: const Extras()).total);
  });

  test('the same name and age twice on one batch needs a second look', () {
    final batch = phone.openBatch();
    phone.join('Zara Ansari');
    phone.book(batch, friends: 1);
    Booking again({bool sure = false}) => bookings().book(
      batchId: batch.id,
      people: const [Participant(name: 'Friend 1', age: 30)],
      sureOfNames: sure,
    );
    expect(again, refuses(Refusal.clash));
    expect(again(sure: true).heads, 1);
    expect(
      () => bookings().book(
        batchId: batch.id,
        people: const [
          Participant(name: 'Om', age: 9),
          Participant(name: 'Ira', age: 14),
        ],
      ),
      refuses(Refusal.invalid),
    );
  });
}
