import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/revenue.dart';

import '../domain/sample.dart';
import 'phone.dart';

Batch _batch(String id, DateTime start, {int capacity = 10, int offlineSeats = 0}) => Batch(
  id: id,
  trekId: 'ridge',
  organiserId: 'u-meera',
  start: start,
  days: 4,
  capacity: capacity,
  offlineSeats: offlineSeats,
  priceInr: 10000,
  meetingPoint: 'Gate',
);

Booking _booking(
  String batchId, {
  String trekId = 'ridge',
  int heads = 1,
  required DateTime at,
  int? refundInr,
}) => Booking(
  id: 'bk-$batchId-$heads-${at.month}',
  code: 'TRK-AAAAA',
  userId: 'u',
  trekId: trekId,
  batchId: batchId,
  people: [for (var i = 0; i < heads; i++) const Participant(name: 'P', age: 30)],
  fare: Fare.compute(pricePerHead: 10000, heads: heads, days: 4),
  createdAt: at,
  status: refundInr == null ? BookingStatus.confirmed : BookingStatus.cancelled,
  refundInr: refundInr,
);

void main() {
  final now = DateTime(2026, 2, 10);

  test('takings leave out GST and what was paid back', () {
    expect(takingsOf(_booking('a', at: now)), 10000);
    expect(takingsOf(_booking('a', at: now, refundInr: 10500)), 0);
    expect(takingsOf(_booking('a', at: now, refundInr: 4200)), 6000);
  });

  test('revenue runs over the year end and shows empty months', () {
    final months = revenueByMonth(
      [
        _booking('a', at: DateTime(2026, 2, 1)),
        _booking('a', at: DateTime(2025, 12, 31, 23), heads: 2),
        _booking('a', at: DateTime(2025, 8, 1)),
      ],
      now,
      months: 4,
    );
    expect(months.map((m) => (m.month.year, m.month.month, m.amountInr, m.bookings)), [
      (2025, 11, 0, 0),
      (2025, 12, 20000, 1),
      (2026, 1, 0, 0),
      (2026, 2, 10000, 1),
    ]);
  });

  test('occupancy counts seats sold elsewhere and never passes full', () {
    final rows = occupancy(
      [
        _batch('a', now, offlineSeats: 3),
        _batch('b', now, capacity: 2),
        _batch('c', now, capacity: 0),
      ],
      [
        _booking('a', heads: 2, at: now),
        _booking('a', heads: 4, at: now, refundInr: 0),
        _booking('b', heads: 3, at: now),
      ],
    );
    expect(rows.map((row) => (row.sold, row.share)), [(5, .5), (3, 1), (0, 0)]);
  });

  test('ranks regions by people and treks by money', () {
    final fort = ridge.copyWith(id: 'fort', name: 'Fort', region: TrekRegion.sahyadri);
    final bookings = [
      _booking('a', heads: 1, at: now),
      _booking('b', trekId: 'fort', heads: 3, at: now),
      _booking('b', trekId: 'fort', heads: 5, at: now, refundInr: 52500),
      _booking('c', trekId: 'gone', heads: 9, at: now),
    ];
    expect(headsByRegion(bookings, [ridge, fort]), [
      (region: TrekRegion.sahyadri, heads: 3),
      (region: TrekRegion.garhwal, heads: 1),
    ]);
    expect(
      topTreks(bookings, [ridge, fort]).map((row) => (row.trek.id, row.heads, row.amountInr)),
      [('fort', 3, 30000), ('ridge', 1, 10000)],
    );
    expect(topTreks(bookings, [ridge, fort], take: 1), hasLength(1));
  });

  test('pays out three days after a batch is home', () {
    final payouts = nextPayouts(
      [
        _batch('paid', now.plusDays(-20)),
        _batch('later', now.plusDays(10)),
        _batch('today', now.plusDays(-6)),
        _batch('empty', now),
      ],
      [
        for (final id in ['paid', 'later', 'today']) _booking(id, at: now.plusDays(-30)),
      ],
      now,
    );
    expect(payouts.map((payout) => (payout.batch.id, payout.dueOn)), [
      ('today', now),
      ('later', now.plusDays(16)),
    ]);
  });

  test('an organiser sees their own books, an admin all, a trekker none', () {
    final phone = Phone();
    final batch = phone.openBatch();
    phone.as(DemoAccounts.member);
    phone.book(batch);
    expect(phone.read(booksProvider).batches, isEmpty);
    expect(phone.read(booksProvider).bookings, isEmpty);

    phone.as(DemoAccounts.organiser);
    final books = phone.read(booksProvider);
    expect(books.batches.map((b) => b.organiserId).toSet(), {DemoAccounts.organiser});
    expect(books.bookings.map((b) => b.batchId), contains(batch.id));

    phone.as(DemoAccounts.admin);
    expect(phone.read(booksProvider).batches, hasLength(phone.read(batchesProvider).length));
    expect(phone.read(booksProvider).bookings, hasLength(phone.read(bookingsProvider).length));
    phone.join('Other Organiser', role: Role.organiser);
    expect(phone.read(booksProvider).batches, isEmpty);
  });
}
