import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/notices.dart';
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
