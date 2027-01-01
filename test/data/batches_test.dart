import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/wording.dart';

import '../domain/sample.dart';
import 'phone.dart';

void main() {
  late Phone phone;
  late BatchesNotifier batches;
  setUp(() {
    phone = Phone();
    batches = phone.read(batchesProvider.notifier);
  });

  Batch now(Batch batch) => phone.read(batchByIdProvider(batch.id))!;

  group('opening a batch', () {
    test('puts it on sale at once, soonest first', () {
      final trek = phone.listTrek(ridge.copyWith(avoidMonths: const []));
      final later = phone.openBatch(trek: trek, inDays: 30);
      final sooner = phone.openBatch(trek: trek, inDays: 10);
      phone.as(null);
      expect(phone.read(openBatchesForProvider(trek.id)).map((b) => b.id), [sooner.id, later.id]);
    });

    test('takes the length from the trek unless told otherwise', () {
      final trek = phone.listTrek(ridge.copyWith(avoidMonths: const []));
      phone.as(DemoAccounts.organiser);
      final batch = batches.create(
        trekId: trek.id,
        start: phone.now.plusDays(9),
        capacity: 8,
        priceInr: 9000,
        meetingPoint: ' Gate ',
      );
      expect(batch.days, trek.days);
      expect(batch.meetingPoint, 'Gate');
      expect(batch.organiserId, DemoAccounts.organiser);
      expect(batch.start, phone.now.plusDays(9).dateOnly);
    });

    test('refuses dates and numbers that cannot work', () {
      final trek = phone.listTrek();
      phone.as(DemoAccounts.organiser);
      Batch open({
        String? trekId,
        DateTime? start,
        int days = 4,
        int capacity = 8,
        int offlineSeats = 0,
        int priceInr = 9000,
        String meetingPoint = 'Gate',
      }) => batches.create(
        trekId: trekId ?? trek.id,
        start: start ?? phone.now.plusDays(9),
        days: days,
        capacity: capacity,
        offlineSeats: offlineSeats,
        priceInr: priceInr,
        meetingPoint: meetingPoint,
      );
      for (final wrong in <void Function()>[
        () => open(trekId: 'none'),
        () => open(start: phone.now),
        () => open(start: DateTime(2026, 7, 20)),
        () => open(days: 0),
        () => open(capacity: 0),
        () => open(offlineSeats: 9),
        () => open(offlineSeats: -1),
        () => open(priceInr: -1),
        // A slip of the finger, not a gift.
        () => open(priceInr: 0),
        () => open(meetingPoint: ' '),
      ]) {
        expect(wrong, refuses(Refusal.invalid));
      }
      open();
    });
  });

  group('changing a batch', () {
    test('is for its own organiser', () {
      final batch = phone.openBatch();
      phone.join('Other Organiser', role: Role.organiser);
      expect(() => batches.update(batch.id, priceInr: 1), refuses(Refusal.notYours));
      expect(() => batches.cancel(batch.id), refuses(Refusal.notYours));
      expect(() => batches.assignLeader(batch.id, null), refuses(Refusal.notYours));
      expect(() => batches.setStatus(batch.id, BatchStatus.onTrail), refuses(Refusal.notYours));
      expect(now(batch).priceInr, batch.priceInr);
    });

    test('tells everyone booked about a new plan, not about a new price', () {
      final batch = phone.openBatch();
      phone.as(DemoAccounts.member);
      phone.book(batch);
      final before = phone.read(myNoticesProvider).length;

      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, priceInr: 12000, note: 'Bring a mug');
      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider), hasLength(before));

      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, reportAt: '05:30');
      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider), hasLength(before + 1));
      expect(phone.read(myNoticesProvider).first.body, contains('5:30 am'));
    });

    test('new days and a new place together say what both were', () {
      final batch = phone.openBatch(inDays: 40);
      final trekker = phone.join('Zara Ansari');
      phone.book(batch);
      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, start: phone.now.plusDays(41), meetingPoint: 'The new bridge');
      phone.as(trekker.id);
      final told = phone.read(myNoticesProvider).first.body;
      expect(told, contains('Report at The new bridge'));
      expect(told, contains('It was ${batch.meetingPoint}.'));
    });

    test('a new time or place is set beside the old one', () {
      final batch = phone.openBatch();
      phone.as(DemoAccounts.member);
      phone.book(batch);
      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, reportAt: '05:30', meetingPoint: 'Bus stand');
      phone.as(DemoAccounts.member);
      final notice = phone.read(myNoticesProvider).first;
      expect(notice.body, allOf(contains('Bus stand'), contains('5:30 am')));
      expect(notice.body, allOf(contains('Gate'), contains('6:30 am')));
    });

    test('new dates say what was, what is and why, and let people leave with all of it', () {
      final leader = phone.join('One Leader', role: Role.leader);
      final batch = phone.openBatch(inDays: 6, leaderId: leader.id);
      final zara = phone.join('Zara Ansari');
      final hers = phone.book(batch);
      phone.as(DemoAccounts.member);
      final mine = phone.book(batch, friends: 1);

      phone.as(DemoAccounts.organiser);
      batches.update(
        batch.id,
        start: batch.start.plusDays(12),
        reason: 'The road to the trailhead is shut',
      );
      for (final id in [DemoAccounts.member, leader.id]) {
        phone.as(id);
        final notice = phone.read(myNoticesProvider).first;
        // From 21 to 24 May, and now from 2 to 5 June.
        expect(notice.title, 'Test Ridge has moved to 2 Jun');
        expect(notice.body, contains('from 2 to 5 Jun now, not from 21 to 24 May.'));
        expect(notice.body, contains('The road to the trailhead is shut.'));
        expect(notice.body.contains('cancel by 22 May'), id == DemoAccounts.member);
      }

      // Eleven days ahead, when a change of mind gives 40%.
      phone.as(DemoAccounts.member);
      phone.now = phone.now.plusDays(7);
      expect(phone.read(bookingsProvider.notifier).cancel(mine.id), mine.fare.total);

      // A day later it is a change of mind like any other.
      phone.now = phone.now.plusDays(1);
      phone.as(zara.id);
      expect(phone.read(bookingsProvider.notifier).cancel(hers.id), hers.fare.total * 40 ~/ 100);

      // Whoever books the new dates knows them.
      phone.join('Imran Sheikh');
      final late = phone.book(batch);
      expect(phone.read(bookingsProvider.notifier).cancel(late.id), late.fare.total * 40 ~/ 100);
    });

    test('a batch made longer tells people when they are home', () {
      final batch = phone.openBatch(inDays: 6, days: 5);
      phone.as(DemoAccounts.member);
      final booking = phone.book(batch);
      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, days: 8);
      phone.as(DemoAccounts.member);
      final notice = phone.read(myNoticesProvider).first;
      expect(notice.title, 'Test Ridge now ends on 28 May');
      expect(notice.body, contains('from 21 to 28 May now, not from 21 to 25 May.'));
      // It starts before a week is over, and until then they may leave.
      expect(notice.body, contains('cancel by 21 May'));
      expect(phone.read(bookingsProvider.notifier).cancel(booking.id), booking.fare.total);
    });

    test('a move is still known after the app was closed', () async {
      final batch = phone.openBatch(inDays: 6);
      phone.as(DemoAccounts.member);
      final booking = phone.book(batch);
      phone.as(DemoAccounts.organiser);
      phone.read(batchesProvider.notifier).update(batch.id, start: batch.start.plusDays(3));
      phone.as(DemoAccounts.member);
      await phone.restart();
      final moved = phone.read(bookingByIdProvider(booking.id))!.moved!;
      expect((moved.start, moved.days), (batch.start, batch.days));
      expect(phone.read(bookingsProvider.notifier).cancel(booking.id), booking.fare.total);
    });

    test('the record says what was opened and what was changed', () {
      String last() => phone.read(auditProvider).first.text;
      final batch = phone.openBatch(inDays: 6, capacity: 10, offlineSeats: 2);
      expect(last(), 'Opened Test Ridge, 21 May: 10 seats at ₹10,000.');
      phone.as(DemoAccounts.member);
      phone.book(batch, friends: 1);
      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, priceInr: 9000, capacity: 12, offlineSeats: 1);
      expect(
        last(),
        'Changed Test Ridge, 21 May: price ₹10,000 to ₹9,000, seats 10 to 12, '
        'sold outside the app 2 to 1. 2 people booked.',
      );
      batches.update(batch.id, start: batch.start.plusDays(1), days: 5, reason: 'Snow');
      expect(last(), 'Moved Test Ridge from 21 May to 22 May: 4 to 5 days. 2 people booked. Snow.');
      final entries = phone.read(auditProvider).length;
      batches.update(batch.id, priceInr: 9000);
      expect(phone.read(auditProvider), hasLength(entries));
    });

    test('cannot drop below the seats already sold', () {
      final batch = phone.openBatch(capacity: 10, offlineSeats: 2);
      phone.as(DemoAccounts.member);
      phone.book(batch, friends: 3);
      phone.as(DemoAccounts.organiser);
      expect(() => batches.update(batch.id, capacity: 5), refuses(Refusal.invalid));
      expect(() => batches.update(batch.id, offlineSeats: 7), refuses(Refusal.invalid));
      batches.update(batch.id, capacity: 6);
      expect(phone.read(seatsLeftProvider(batch.id)), 0);
    });

    test('still moves the meeting point on the morning itself', () {
      final batch = phone.openBatch(inDays: 1);
      phone.now = phone.now.plusDays(1);
      batches.update(batch.id, meetingPoint: 'The other gate');
      expect(now(batch).meetingPoint, 'The other gate');
      expect(
        () => batches.update(batch.id, start: phone.now.plusDays(-1)),
        refuses(Refusal.invalid),
      );
    });
  });

  group('leaders', () {
    test('are told when they get a batch and when they lose it', () {
      final first = phone.join('First Leader', role: Role.leader);
      final second = phone.join('Second Leader', role: Role.leader);
      final batch = phone.openBatch(leaderId: first.id);
      expect(phone.read(auditProvider).first.text, startsWith('Put First Leader in charge'));
      batches.assignLeader(batch.id, second.id);
      expect(now(batch).leaderId, second.id);

      phone.as(first.id);
      expect(phone.read(myNoticesProvider).first.title, startsWith('You are no longer leading'));
      expect(phone.read(myBatchesProvider), isEmpty);
      phone.as(second.id);
      expect(phone.read(myNoticesProvider).first.title, startsWith('You are leading'));
      expect(phone.read(myBatchesProvider).single.id, batch.id);

      phone.as(DemoAccounts.organiser);
      batches.assignLeader(batch.id, null);
      expect(now(batch).leaderId, isNull);
    });

    test('are named to everybody who has a seat, and so is the next one', () {
      final first = phone.join('First Leader', role: Role.leader);
      final second = phone.join('Second Leader', role: Role.leader);
      final batch = phone.openBatch();
      final stays = phone.join('Zara Ansari');
      phone.book(batch);
      final leaves = phone.join('Dev Malhotra');
      phone.read(bookingsProvider.notifier).cancel(phone.book(batch).id);

      String? told(AppUser user, String? leaderId) {
        phone.as(user.id);
        final before = phone.read(myNoticesProvider).length;
        phone.as(DemoAccounts.organiser);
        batches.assignLeader(batch.id, leaderId);
        phone.as(user.id);
        final notices = phone.read(myNoticesProvider);
        if (notices.length == before) return null;
        expect(notices.first.route, Routes.room(batch.id));
        return '${notices.first.title}. ${notices.first.body}';
      }

      expect(told(stays, first.id), contains('is led by First Leader. You can call First'));
      expect(told(stays, second.id), contains('Second Leader leads it, not First Leader.'));
      expect(told(stays, null), contains('has no leader for now. Second Leader does not lead it'));
      expect(told(leaves, first.id), isNull);
    });

    test('take their note from the top of the room when they go', () {
      final first = phone.join('First Leader', role: Role.leader);
      final second = phone.join('Second Leader', role: Role.leader);
      final batch = phone.openBatch(leaderId: first.id);
      final room = roomProvider(batch.id);
      phone.read(room.notifier).sendPinned('Bring two litres of water.');
      phone.as(first.id);
      phone.read(room.notifier).sendPinned('I lead this one. We start at six.');

      phone.as(DemoAccounts.organiser);
      batches.assignLeader(batch.id, second.id);
      expect(phone.read(room).map((message) => (message.text, message.pinned)), [
        ('Bring two litres of water.', true),
        ('I lead this one. We start at six.', false),
      ]);
    });

    test('change along with the dates, or nothing changes at all', () {
      final first = phone.join('First Leader', role: Role.leader);
      final second = phone.join('Second Leader', role: Role.leader);
      final elsewhere = phone.openBatch(inDays: 20, days: 4, leaderId: second.id);
      final batch = phone.openBatch(inDays: 40, days: 4, leaderId: first.id);
      void move(int inDays, String? leaderId) => batches.update(
        batch.id,
        start: phone.now.plusDays(inDays),
        priceInr: 7000,
        leaderId: () => leaderId,
      );

      final before = now(batch).toJson();
      expect(() => move(21, second.id), refuses(Refusal.clash));
      expect(() => move(21, DemoAccounts.member), refuses(Refusal.invalid));
      expect(now(batch).toJson(), before);

      // Only whoever comes has to be free on the new dates.
      batches.assignLeader(elsewhere.id, null);
      phone.openBatch(inDays: 30, days: 4, leaderId: first.id);
      move(31, second.id);
      expect(now(batch).leaderId, second.id);
      expect(now(batch).start, phone.now.plusDays(31));

      // Each hears of it once.
      List<String> titles() => [
        for (final notice in phone.read(myNoticesProvider))
          if (notice.title.contains(shortDate(now(batch).start)) || notice.title.contains('plan'))
            notice.title,
      ];
      phone.as(first.id);
      expect(titles(), isEmpty);
      // By the day they know it by.
      expect(
        phone.read(myNoticesProvider).map((notice) => notice.title),
        contains('You are no longer leading Test Ridge, ${shortDate(batch.start)}'),
      );
      phone.as(second.id);
      expect(titles(), [startsWith('You are leading')]);
    });

    test('who cannot lead any more keep nobody from moving a batch', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      phone.openBatch(inDays: 20, days: 4, leaderId: leader.id);
      final batch = phone.openBatch(inDays: 40, days: 4, leaderId: leader.id);
      phone.as(DemoAccounts.admin);
      phone.read(usersProvider.notifier).setSuspended(leader.id, true);
      phone.as(DemoAccounts.organiser);
      batches.update(batch.id, start: phone.now.plusDays(21));
      expect(now(batch).start, phone.now.plusDays(21).dateOnly);
    });

    test('can be there from the start', () {
      final leader = phone.join('One Leader', role: Role.leader);
      final busy = phone.openBatch(inDays: 10, days: 4, leaderId: leader.id);
      Batch open(int inDays, String leaderId) => batches.create(
        trekId: busy.trekId,
        start: phone.now.plusDays(inDays),
        days: 4,
        capacity: 8,
        priceInr: 5000,
        meetingPoint: 'Gate',
        leaderId: leaderId,
      );
      final count = phone.read(batchesProvider).length;
      expect(() => open(12, leader.id), refuses(Refusal.clash));
      expect(phone.read(batchesProvider), hasLength(count));
      expect(open(14, leader.id).leaderId, leader.id);
      phone.as(leader.id);
      expect(phone.read(myNoticesProvider).first.title, startsWith('You are leading'));
    });

    test('cannot be in two places at once', () {
      final leader = phone.join('One Leader', role: Role.leader);
      final batch = phone.openBatch(inDays: 10, days: 4, leaderId: leader.id);
      final overlapping = phone.openBatch(inDays: 13, days: 4);
      final after = phone.openBatch(inDays: 14, days: 4, leaderId: leader.id);

      expect(() => batches.assignLeader(overlapping.id, leader.id), refuses(Refusal.clash));
      final option = phone
          .read(leaderOptionsProvider(overlapping.id))
          .firstWhere((option) => option.leader.id == leader.id);
      expect(option.busyWith?.id, anyOf(batch.id, after.id));
      expect(() => batches.update(after.id, start: phone.now.plusDays(12)), refuses(Refusal.clash));

      batches.cancel(batch.id);
      batches.cancel(after.id);
      batches.assignLeader(overlapping.id, leader.id);
      expect(now(overlapping).leaderId, leader.id);
    });

    test('have to be leaders in good standing', () {
      final leader = phone.join('Paused Leader', role: Role.leader);
      phone.as(DemoAccounts.admin);
      phone.read(usersProvider.notifier).setSuspended(leader.id, true);
      final batch = phone.openBatch();
      for (final id in [leader.id, DemoAccounts.member, 'u-nobody']) {
        expect(() => batches.assignLeader(batch.id, id), refuses(Refusal.invalid), reason: id);
      }
      expect(
        phone.read(leaderOptionsProvider(batch.id)).map((option) => option.leader.id),
        isNot(contains(leader.id)),
      );
    });
  });

  test('calling a batch off pays everyone back in full and tells them why', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(inDays: 2, leaderId: leader.id);
    final zara = phone.join('Zara Ansari');
    final gone = phone.book(batch);
    phone.read(bookingsProvider.notifier).cancel(gone.id);
    phone.as(DemoAccounts.member);
    final booking = phone.book(batch, friends: 1);

    phone.as(DemoAccounts.organiser);
    batches.cancel(batch.id, reason: 'Heavy snow on the pass.');
    expect(now(batch).status, BatchStatus.cancelled);
    final after = phone.read(bookingByIdProvider(booking.id))!;
    expect(after.status, BookingStatus.cancelled);
    expect(after.refundInr, booking.fare.total);
    expect(phone.read(bookingByIdProvider(gone.id))!.refundInr, 0);
    expect(() => batches.cancel(batch.id), refuses(Refusal.tooLate));

    for (final id in [DemoAccounts.member, leader.id]) {
      phone.as(id);
      final notice = phone.read(myNoticesProvider).first;
      expect(notice.title, contains('called off'));
      expect(notice.body, contains('Heavy snow on the pass.'));
    }
    phone.as(zara.id);
    expect(phone.read(myNoticesProvider).first.title, startsWith('Booking cancelled'));
  });

  group('a batch on the move', () {
    test('goes forward only, and not before its day', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 2, leaderId: leader.id);
      phone.as(leader.id);
      expect(() => batches.setStatus(batch.id, BatchStatus.completed), refuses(Refusal.tooLate));
      expect(() => batches.setStatus(batch.id, BatchStatus.onTrail), refuses(Refusal.invalid));

      phone.now = phone.now.plusDays(2);
      batches.setStatus(batch.id, BatchStatus.onTrail);
      expect(phone.read(onTrailBatchProvider)!.id, batch.id);
      expect(() => batches.setStatus(batch.id, BatchStatus.open), refuses(Refusal.tooLate));
      phone.as(DemoAccounts.organiser);
      expect(() => batches.cancel(batch.id), refuses(Refusal.tooLate));
      expect(() => batches.update(batch.id, priceInr: 1), refuses(Refusal.tooLate));

      phone.as(leader.id);
      batches.setStatus(batch.id, BatchStatus.completed);
      expect(phone.read(onTrailBatchProvider), isNull);
      expect(() => batches.setStatus(batch.id, BatchStatus.onTrail), refuses(Refusal.tooLate));
    });

    test('that nobody marked as started can be closed once it is over', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, days: 1, leaderId: leader.id);
      final empty = phone.openBatch(inDays: 1, days: 1);
      final came = phone.join('Zara Ansari');
      final booking = phone.book(batch);

      phone.now = phone.now.plusDays(1);
      phone.as(leader.id);
      phone.read(bookingsProvider.notifier).checkIn(booking.id, booking.people.single.id);
      // Not on the day itself: then it has to start first.
      expect(() => batches.setStatus(batch.id, BatchStatus.completed), refuses(Refusal.tooLate));

      phone.now = phone.now.plusDays(1);
      phone.wake();
      batches.setStatus(batch.id, BatchStatus.completed);
      expect(phone.read(bookingByIdProvider(booking.id))!.status, BookingStatus.completed);
      phone.as(came.id);
      expect(phone.read(passportProvider).stamps, hasLength(1));

      // Nobody was checked in to this one, so nobody walked.
      phone.as(DemoAccounts.organiser);
      expect(() => batches.setStatus(empty.id, BatchStatus.completed), refuses(Refusal.tooLate));
    });

    test('that was walked can be neither moved nor called off', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, days: 1, leaderId: leader.id);
      final came = phone.join('Zara Ansari');
      final booking = phone.book(batch);
      phone.now = phone.now.plusDays(1);
      phone.as(leader.id);
      phone.read(bookingsProvider.notifier).checkIn(booking.id, booking.people.single.id);
      phone.now = phone.now.plusDays(1);
      phone
        ..wake()
        ..as(DemoAccounts.organiser);
      expect(
        () => batches.update(batch.id, start: phone.now.plusDays(9)),
        refuses(Refusal.tooLate),
      );
      expect(() => batches.cancel(batch.id), refuses(Refusal.tooLate));
      batches.setStatus(batch.id, BatchStatus.completed);
      phone.as(came.id);
      expect(phone.read(passportProvider).stamps, hasLength(1));
    });

    test('stamps the passports of those who were there when it comes home', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
      final came = phone.join('Zara Ansari');
      final booking = phone.book(batch, friends: 1);
      final stayed = phone.join('Imran Sheikh');
      phone.book(batch);
      final payer = phone.join('Only Pays');
      final gift = phone.book(batch, self: false, friends: 1);

      phone.now = phone.now.plusDays(1);
      phone.as(leader.id);
      final bookings = phone.read(bookingsProvider.notifier);
      bookings.checkIn(booking.id, booking.people.first.id);
      bookings.checkIn(gift.id, gift.people.first.id);
      batches.setStatus(batch.id, BatchStatus.onTrail);
      phone.now = phone.now.plusDays(3);
      batches.setStatus(batch.id, BatchStatus.completed);

      for (final (user, walked) in [
        (leader, true),
        (came, true),
        (stayed, false),
        (payer, false),
      ]) {
        phone.as(user.id);
        final logs = phone.read(myLogsProvider);
        expect(logs.map((log) => log.trekId), walked ? [batch.trekId] : isEmpty, reason: user.name);
        expect(phone.read(passportProvider).stamps, hasLength(walked ? 1 : 0));
        if (walked) {
          final earned = Xp.forExpedition(phone.read(passportProvider).expeditions.single);
          expect(phone.user(user.id).xp - user.xp, greaterThanOrEqualTo(earned));
          expect(phone.read(myNoticesProvider).first.title, contains('in your passport'));
        }
      }
      expect(phone.read(bookingByIdProvider(booking.id))!.status, BookingStatus.completed);
    });

    test('does not stamp twice what someone recorded, nor count a walk on the sofa', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
      final trek = phone.read(trekByIdProvider(batch.trekId))!;
      final recorded = phone.join('Recorded It');
      final a = phone.book(batch);
      final played = phone.join('Played It');
      final b = phone.book(batch);

      phone.now = phone.now.plusDays(1);
      final journal = phone.read(journalProvider.notifier);
      journal.record(walk('lg-live', phone.now, trek: trek, userId: recorded.id));
      final xp = phone.user(played.id).xp;
      journal.record(walk('lg-sofa', phone.now, trek: trek, userId: played.id, simulated: true));
      expect(phone.user(played.id).xp, xp);
      phone.as(played.id);
      expect(phone.read(myLogsProvider).single.simulated, isTrue);
      expect(phone.read(passportProvider).stamps, isEmpty);

      phone.as(leader.id);
      final bookings = phone.read(bookingsProvider.notifier);
      bookings.checkIn(a.id, a.people.first.id);
      bookings.checkIn(b.id, b.people.first.id);
      batches.setStatus(batch.id, BatchStatus.onTrail);
      batches.setStatus(batch.id, BatchStatus.completed);

      phone.as(recorded.id);
      expect(phone.read(myLogsProvider).single.id, 'lg-live');
      phone.as(played.id);
      expect(phone.read(myLogsProvider).where((log) => !log.simulated), hasLength(1));
      expect(phone.read(passportProvider).stamps, hasLength(1));
      expect(phone.user(played.id).xp, greaterThan(xp));
    });
  });

  group('when the authorities close a trek', () {
    test('no batch can be opened, changed or sent off; it can be cancelled', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final trek = phone.listTrek(ridge.copyWith(avoidMonths: const []));
      final batch = phone.openBatch(trek: trek, inDays: 1, leaderId: leader.id);
      phone.read(treksProvider.notifier).put(trek.copyWith(access: Access.closed));

      expect(
        () => phone.openBatch(trek: trek),
        throwsA(
          isA<StoreRefusal>()
              .having((refusal) => refusal.reason, 'reason', Refusal.trekClosed)
              .having(
                (refusal) => refusal.message,
                'message',
                'Test Ridge is closed to trekkers right now.',
              ),
        ),
      );
      expect(() => batches.update(batch.id, priceInr: 1), refuses(Refusal.trekClosed));
      phone.now = phone.now.plusDays(1);
      expect(() => batches.setStatus(batch.id, BatchStatus.onTrail), refuses(Refusal.trekClosed));
      batches.cancel(batch.id);
      expect(now(batch).status, BatchStatus.cancelled);
    });
  });

  group('when something is switched off', () {
    test('organisers with batches ahead hear that their trek is paused, and when it is not', () {
      final batch = phone.openBatch();
      phone.join('Other Organiser', role: Role.organiser);
      final other = phone.read(currentUserProvider)!;
      phone.as(DemoAccounts.admin);
      phone.read(treksProvider.notifier).setPaused(batch.trekId, true);
      phone.as(DemoAccounts.organiser);
      var notice = phone.read(myNoticesProvider).first;
      expect(notice.title, 'Test Ridge is paused');
      expect(notice.body, contains('Nobody can book it'));
      phone.as(other.id);
      expect(
        phone.read(myNoticesProvider).map((notice) => notice.title),
        isNot(contains('Test Ridge is paused')),
      );

      phone.as(DemoAccounts.admin);
      phone.read(treksProvider.notifier).setPaused(batch.trekId, false);
      phone.as(DemoAccounts.organiser);
      notice = phone.read(myNoticesProvider).first;
      expect(notice.title, 'Test Ridge can be booked again');

      // Nobody needs to be told what they did themselves.
      final heard = phone.read(myNoticesProvider).length;
      phone.read(treksProvider.notifier).setPaused(batch.trekId, true);
      expect(phone.read(myNoticesProvider), hasLength(heard));
    });

    test('and that nobody can book at all', () {
      phone.as(DemoAccounts.admin);
      final flags = phone.read(flagsProvider);
      phone.read(flagsProvider.notifier).set(flags.copyWith(bookingOpen: false));
      phone.as(DemoAccounts.organiser);
      expect(phone.read(myNoticesProvider).first.title, 'Booking is closed for everyone');
      phone.as(DemoAccounts.admin);
      phone.read(flagsProvider.notifier).set(flags.copyWith(bookingOpen: true));
      phone.as(DemoAccounts.organiser);
      expect(phone.read(myNoticesProvider).first.title, 'Booking is open again');
    });
  });

  test('only the people running a batch, and the safety desk, see who is on it', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    phone.as(DemoAccounts.member);
    phone.book(batch);
    expect(phone.read(rosterProvider(batch.id)), isEmpty);
    expect(phone.read(headsProvider(batch.id)), 1);

    for (final id in [leader.id, DemoAccounts.organiser, DemoAccounts.admin]) {
      phone.as(id);
      expect(phone.read(rosterProvider(batch.id)), hasLength(1), reason: id);
    }
    phone.join('Other Leader', role: Role.leader);
    expect(phone.read(rosterProvider(batch.id)), isEmpty);
    phone.join('Other Organiser', role: Role.organiser);
    expect(phone.read(rosterProvider(batch.id)), isEmpty);
  });

  test('a phone that stays on over midnight catches up when it is picked up', () {
    final trek = phone.listTrek(ridge.copyWith(avoidMonths: const []));
    final batch = phone.openBatch(trek: trek, inDays: 1);
    phone.join('Zara Ansari');
    phone.book(batch);
    expect(phone.read(openBatchesForProvider(trek.id)), hasLength(1));
    expect(phone.read(nextTripProvider), isNotNull);

    phone.now = phone.now.plusDays(1);
    phone.wake();
    expect(phone.read(openBatchesForProvider(trek.id)), isEmpty);
    expect(phone.read(nextTripProvider), isNotNull);

    phone.now = phone.now.plusDays(4);
    phone.wake();
    expect(phone.read(nextTripProvider), isNull);
  });
}
