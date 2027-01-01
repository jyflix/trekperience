/// Money and occupancy for the organiser's and the admin's dashboards.
///
/// The functions are pure: give them any batches and bookings. [booksProvider]
/// has the ones the signed-in person may look at.
library;

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'batches.dart';
import 'bookings.dart';
import 'guard.dart';

typedef Books = ({List<Batch> batches, List<Booking> bookings});

/// An organiser's own batches with their bookings, all of them for an admin,
/// none for anyone else.
final booksProvider = Provider<Books>((ref) {
  final guard = ref.watch(guardProvider);
  if (!guard.can(Permission.viewRevenue)) {
    return (batches: const [], bookings: const []);
  }
  final seesAll = guard.role == Role.admin;
  final batches = [
    for (final batch in ref.watch(batchesProvider))
      if (seesAll || batch.organiserId == guard.user?.id) batch,
  ];
  final ids = {for (final batch in batches) batch.id};
  return (
    batches: batches,
    bookings: [
      for (final booking in ref.watch(bookingsProvider))
        if (ids.contains(booking.batchId)) booking,
    ],
  );
});

/// What a booking brings in, without GST. Of a cancelled one and of seats that
/// were given up that is the part that was not refunded.
int takingsOf(Booking booking) =>
    _keptOf(booking.fare, booking.isCancelled ? booking.refundInr ?? 0 : 0) +
    keptOfGivenUp(booking);

/// The part of [takingsOf] that stayed from seats somebody gave up while the
/// others kept theirs.
int keptOfGivenUp(Booking booking) => booking.former.fold(
  0,
  (sum, seat) => sum + (seat.fare == null ? 0 : _keptOf(seat.fare!, seat.refundInr)),
);

int _keptOf(Fare fare, int refund) {
  final net = fare.total - fare.gst;
  return fare.total == 0 ? net : net * (fare.total - refund) ~/ fare.total;
}

typedef MonthTakings = ({DateTime month, int amountInr, int bookings});

/// Takings of the last [months] months by the date people booked, oldest first
/// and including months without any.
List<MonthTakings> revenueByMonth(Iterable<Booking> bookings, DateTime now, {int months = 6}) => [
  for (var back = months - 1; back >= 0; back--)
    _takingsIn(DateTime(now.year, now.month - back), bookings),
];

MonthTakings _takingsIn(DateTime month, Iterable<Booking> bookings) {
  final made = bookings.where(
    (booking) => booking.createdAt.year == month.year && booking.createdAt.month == month.month,
  );
  return (
    month: month,
    amountInr: made.fold(0, (sum, booking) => sum + takingsOf(booking)),
    bookings: made.length,
  );
}

/// [sold] counts seats sold outside the app too. [share] runs from 0 to 1.
typedef Occupancy = ({Batch batch, int sold, double share});

/// One entry per batch, in the order given.
List<Occupancy> occupancy(Iterable<Batch> batches, Iterable<Booking> bookings) {
  final heads = <String, int>{};
  for (final booking in bookings) {
    if (booking.isCancelled) continue;
    heads[booking.batchId] = (heads[booking.batchId] ?? 0) + booking.heads;
  }
  return [
    for (final batch in batches) _occupancyOf(batch, batch.offlineSeats + (heads[batch.id] ?? 0)),
  ];
}

Occupancy _occupancyOf(Batch batch, int sold) =>
    (batch: batch, sold: sold, share: batch.capacity == 0 ? 0 : math.min(1, sold / batch.capacity));

/// People booked per region, the busiest first. Cancelled bookings are left
/// out, and so are regions without any.
List<({TrekRegion region, int heads})> headsByRegion(
  Iterable<Booking> bookings,
  Iterable<Trek> treks,
) {
  final regions = {for (final trek in treks) trek.id: trek.region};
  final heads = <TrekRegion, int>{};
  for (final booking in bookings) {
    final region = regions[booking.trekId];
    if (region == null || booking.isCancelled) continue;
    heads[region] = (heads[region] ?? 0) + booking.heads;
  }
  return [
    for (final MapEntry(key: region, value: count) in heads.entries) (region: region, heads: count),
  ]..sort((a, b) {
    final order = b.heads.compareTo(a.heads);
    return order != 0 ? order : a.region.index.compareTo(b.region.index);
  });
}

/// The treks that bring in the most, best first.
List<({Trek trek, int heads, int amountInr})> topTreks(
  Iterable<Booking> bookings,
  Iterable<Trek> treks, {
  int take = 5,
}) {
  final heads = <String, int>{}, amounts = <String, int>{};
  for (final booking in bookings) {
    final id = booking.trekId;
    amounts[id] = (amounts[id] ?? 0) + takingsOf(booking);
    if (!booking.isCancelled) heads[id] = (heads[id] ?? 0) + booking.heads;
  }
  final ranked =
      [
        for (final trek in treks)
          if ((amounts[trek.id] ?? 0) > 0)
            (trek: trek, heads: heads[trek.id] ?? 0, amountInr: amounts[trek.id]!),
      ]..sort((a, b) {
        final order = b.amountInr.compareTo(a.amountInr);
        return order != 0 ? order : a.trek.name.compareTo(b.trek.name);
      });
  return ranked.take(take).toList();
}

/// Organisers are paid this many days after a batch comes home, once anything
/// that went wrong has been settled.
const payoutAfterDays = 3;

typedef Payout = ({Batch batch, DateTime dueOn, int amountInr});

/// Money still on its way to the organiser, soonest first.
List<Payout> nextPayouts(Iterable<Batch> batches, Iterable<Booking> bookings, DateTime now) {
  final amounts = <String, int>{};
  for (final booking in bookings) {
    final id = booking.batchId;
    amounts[id] = (amounts[id] ?? 0) + takingsOf(booking);
  }
  return [
      for (final batch in batches)
        if ((amounts[batch.id] ?? 0) > 0)
          (batch: batch, dueOn: batch.end.plusDays(payoutAfterDays), amountInr: amounts[batch.id]!),
    ].where((payout) => now.daysUntil(payout.dueOn) >= 0).toList()
    ..sort((a, b) => a.dueOn.compareTo(b.dueOn));
}
