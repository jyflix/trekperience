import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/revenue.dart';
import 'package:trekperience/data/store/users.dart';

import 'phone.dart';

/// What a paused account, or a lost role, means for everybody who counts on
/// the person.
void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  Notice newest(String userId) {
    phone.as(userId);
    return phone.read(myNoticesProvider).first;
  }

  void suspend(String userId, {bool suspended = true}) {
    phone.as(DemoAccounts.admin);
    phone.read(usersProvider.notifier).setSuspended(userId, suspended, reason: 'Not real');
  }

  group('an organiser who is paused', () {
    test('sells nothing until they are back', () {
      final batch = phone.openBatch();
      suspend(DemoAccounts.organiser);
      phone.as(DemoAccounts.member);
      expect(phone.read(openBatchesForProvider(batch.trekId)), isEmpty);
      expect(phone.read(isLookedAfterProvider(batch.id)), isFalse);
      expect(() => phone.book(batch), refuses(Refusal.tooLate));

      suspend(DemoAccounts.organiser, suspended: false);
      phone.as(DemoAccounts.member);
      expect(phone.read(openBatchesForProvider(batch.trekId)), [batch]);
      expect(phone.book(batch).isCancelled, isFalse);
    });

    test('is news for whoever has booked and whoever leads, and so is their return', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      final trekker = phone.join('Zara Ansari');
      final booking = phone.book(batch);

      suspend(DemoAccounts.organiser);
      final told = newest(trekker.id);
      expect(told.title, 'Kedar Ridge Treks has stopped selling seats');
      expect(told.body, contains('Test Ridge'));
      expect(told.body, contains('stays booked'));
      expect(told.route, Routes.pass(booking.id));
      expect(told.body, isNot(contains('Not real')), reason: 'the reason is theirs alone');
      expect(newest(leader.id).title, told.title);

      suspend(DemoAccounts.organiser, suspended: false);
      expect(newest(trekker.id).title, 'Kedar Ridge Treks is back');
      expect(newest(leader.id).title, 'Kedar Ridge Treks is back');
    });

    test('lets everybody leave with all their money until they are back', () {
      final batch = phone.openBatch(inDays: 10);
      final trekker = phone.join('Zara Ansari');
      final first = phone.book(batch, friends: 2);
      final other = phone.join('Om Negi');
      final second = phone.book(batch);
      phone.as(trekker.id);
      int steps(int paid) => RefundPolicy.refundFor(paid, batch.start, phone.now);

      suspend(DemoAccounts.organiser);
      expect(newest(trekker.id).body, contains('If you cancel before that, all ₹'));
      expect(newest(other.id).body, contains('If you cancel before that, all ₹'));
      phone.as(trekker.id);
      final share = first.fare.shareOf(3).total;
      expect(
        phone.read(bookingsProvider.notifier).giveUpSeat(first.id, first.people.last.id),
        share,
      );
      expect(phone.read(bookingsProvider.notifier).cancel(first.id), first.fare.total - share);
      final gone = Booking.fromJson(phone.read(bookingByIdProvider(first.id))!.toJson());
      expect(gone.returnedInr, gone.paidInr);
      expect(takingsOf(gone), 0);
      // Nothing else says later why so much came back.
      expect(gone.cancelReason, startsWith('Kedar Ridge Treks had stopped selling seats'));
      expect(gone.cancelledByOther, isFalse);
      expect(newest(trekker.id).body, contains('all of it came back'));
      expect(newest(DemoAccounts.organiser).body, contains('you are not selling seats'));

      suspend(DemoAccounts.organiser, suspended: false);
      expect(newest(other.id).body, contains('the usual refund steps count'));
      expect(steps(second.fare.total), lessThan(second.fare.total));
      expect(phone.read(bookingsProvider.notifier).cancel(second.id), steps(second.fare.total));
      expect(phone.read(bookingByIdProvider(second.id))!.cancelReason, isEmpty);
    });

    test('gives nothing back for a trek that was walked and only not closed', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 2, leaderId: leader.id);
      phone.join('Zara Ansari');
      final walked = phone.book(batch);
      final late = phone.join('Om Negi');
      final missed = phone.book(batch);
      phone
        ..now = batch.start
        ..wake()
        ..as(leader.id);
      phone.read(bookingsProvider.notifier).checkIn(walked.id, walked.people.single.id);
      suspend(DemoAccounts.organiser);
      phone.as(late.id);
      expect(phone.read(isLeftAloneProvider(batch.id)), isTrue);
      phone
        ..now = batch.end.plusDays(1)
        ..wake();
      expect(phone.read(isLeftAloneProvider(batch.id)), isFalse);
      expect(phone.read(bookingsProvider.notifier).cancel(missed.id), 0);
    });

    test('and one who is no longer an organiser come to the same', () {
      final batch = phone.openBatch();
      final trekker = phone.join('Zara Ansari');
      phone.book(batch);
      phone.as(DemoAccounts.admin);
      phone.read(usersProvider.notifier).setRole(DemoAccounts.organiser, Role.member);
      expect(newest(trekker.id).title, 'Kedar Ridge Treks has stopped selling seats');
      expect(phone.read(openBatchesForProvider(batch.trekId)), isEmpty);
      // A second blow changes nothing for anybody else.
      suspend(DemoAccounts.organiser);
      phone.as(trekker.id);
      expect(
        phone.read(myNoticesProvider).where((notice) => notice.title.startsWith('Kedar Ridge')),
        hasLength(1),
      );
    });
  });

  group('the batches of an organiser who is paused', () {
    void callOff(Batch batch, {String by = DemoAccounts.admin, String reason = ''}) {
      phone.as(by);
      phone.read(batchesProvider.notifier).cancel(batch.id, reason: reason);
    }

    test('can be called off by an admin, with everything back and everybody told', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      // So near that a trekker who cancels would get nothing.
      final batch = phone.openBatch(inDays: 3, leaderId: leader.id);
      final trekker = phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);
      suspend(DemoAccounts.organiser);
      callOff(batch, reason: 'nobody can run it');

      expect(phone.read(batchByIdProvider(batch.id))!.status, BatchStatus.cancelled);
      final after = phone.read(bookingByIdProvider(booking.id))!;
      expect((after.isCancelled, after.refundInr), (true, booking.fare.total));
      expect(phone.read(auditProvider).first.text, contains('Kedar Ridge Treks'));
      expect(newest(trekker.id).title, contains('is called off'));
      expect(newest(trekker.id).body, contains('Nobody can run it.'));
      expect(newest(leader.id).title, contains('is called off'));
      expect(newest(DemoAccounts.organiser).title, contains('is called off'));
      expect(newest(DemoAccounts.organiser).body, contains('An admin'));
    });

    test('are theirs alone again once they are back', () {
      final batch = phone.openBatch();
      expect(() => callOff(batch), refuses(Refusal.notYours));
      suspend(DemoAccounts.organiser);
      suspend(DemoAccounts.organiser, suspended: false);
      expect(() => callOff(batch), refuses(Refusal.notYours));
      callOff(batch, by: DemoAccounts.organiser);
      expect(phone.read(batchByIdProvider(batch.id))!.status, BatchStatus.cancelled);
    });

    test('are nobody else’s business, and the admin can change nothing else', () {
      final batch = phone.openBatch();
      suspend(DemoAccounts.organiser);
      expect(() => callOff(batch, by: DemoAccounts.leader), isDenied);
      expect(() => callOff(batch, by: 'u-rohan'), refuses(Refusal.notYours));
      expect(() => callOff(batch, by: DemoAccounts.organiser), refuses(Refusal.suspended));
      phone.as(DemoAccounts.admin);
      final batches = phone.read(batchesProvider.notifier);
      expect(() => batches.update(batch.id, priceInr: 1), isDenied);
      expect(() => batches.assignLeader(batch.id, null), isDenied);
    });

    test('go on when they are out already, and nobody on the way is alarmed', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
      final trekker = phone.join('Zara Ansari');
      phone.book(batch);
      phone
        ..now = phone.now.plusDays(1)
        ..wake()
        ..as(leader.id);
      phone.read(batchesProvider.notifier).setStatus(batch.id, BatchStatus.onTrail);
      suspend(DemoAccounts.organiser);
      for (final id in [trekker.id, leader.id]) {
        phone.as(id);
        expect(
          phone.read(myNoticesProvider).where((notice) => notice.title.startsWith('Kedar Ridge')),
          isEmpty,
        );
      }
      expect(() => callOff(batch), refuses(Refusal.tooLate));
    });
  });

  test('a leader who is paused is missed by the organisers, once each', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final first = phone.openBatch(leaderId: leader.id);
    phone.openBatch(inDays: 60, leaderId: leader.id);
    suspend(leader.id);
    final told = newest(DemoAccounts.organiser);
    expect(told.title, 'Bikram Rai cannot lead for now');
    expect(told.body, contains('2 batches'));
    expect(told.route, Routes.editBatch(first.id));
    expect(
      phone.read(myNoticesProvider).where((notice) => notice.title == told.title),
      hasLength(1),
    );
    suspend(leader.id, suspended: false);
    expect(newest(DemoAccounts.organiser).title, 'Bikram Rai can lead again');
  });

  group('a trekker who is paused', () {
    test('keeps their seat, and whoever runs the batch hears that', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      final trekker = phone.join('Zara Ansari');
      phone.book(batch, friends: 1);
      suspend(trekker.id);
      expect(newest(trekker.id).body, contains('stay booked, and you can cancel them'));
      for (final runs in [DemoAccounts.organiser, leader.id]) {
        final told = newest(runs);
        expect(told.title, 'Zara Ansari’s account is paused');
        expect(told.body, contains('2 seats on Test Ridge'));
      }
    });

    test('can give it up and gets the refund, but not take another', () {
      final batch = phone.openBatch(inDays: 40);
      final trekker = phone.join('Zara Ansari');
      final booking = phone.book(batch);
      suspend(trekker.id);
      phone.as(trekker.id);
      final refund = phone.read(bookingsProvider.notifier).cancel(booking.id);
      expect(refund, RefundPolicy.refundFor(booking.fare.total, batch.start, phone.now));
      expect(newest(DemoAccounts.organiser).title, startsWith('1 seat freed on Test Ridge'));
      phone.as(trekker.id);
      expect(() => phone.book(batch), refuses(Refusal.suspended));
    });

    test('who is out already is not said to be able to cancel', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
      final trekker = phone.join('Zara Ansari');
      phone.book(batch);
      phone
        ..now = phone.now.plusDays(1)
        ..wake()
        ..as(leader.id);
      phone.read(batchesProvider.notifier).setStatus(batch.id, BatchStatus.onTrail);
      suspend(trekker.id);
      expect(newest(trekker.id).body, isNot(contains('cancel')));
      final told = newest(leader.id);
      expect(told.title, 'Zara Ansari’s account is paused');
      expect(told.body, isNot(contains('cancel')));
      expect(told.body, contains('SOS'));
    });

    test('cannot give up somebody else’s', () {
      final batch = phone.openBatch();
      phone.join('Zara Ansari');
      final booking = phone.book(batch);
      suspend(DemoAccounts.organiser);
      phone.as(DemoAccounts.organiser);
      expect(
        () => phone.read(bookingsProvider.notifier).cancel(booking.id),
        refuses(Refusal.suspended),
      );
    });
  });
}
