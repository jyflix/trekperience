import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/clock.dart';
import '../../data/store/revenue.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// What one batch brings its organiser, and when.
@immutable
class PayoutLine {
  const PayoutLine({
    required this.batch,
    required this.trek,
    required this.company,
    required this.dueOn,
    required this.amountInr,
    required this.people,
    required this.keptInr,
    required this.gstInr,
    required this.refundedInr,
    required this.isPaid,
  });

  factory PayoutLine.of(
    Batch batch,
    Iterable<Booking> bookings, {
    required Trek? trek,
    required AppUser? organiser,
    required DateTime now,
  }) {
    var amount = 0, people = 0, kept = 0, gst = 0, refunded = 0;
    for (final booking in bookings) {
      final takings = takingsOf(booking);
      amount += takings;
      refunded += booking.returnedInr;
      if (booking.isCancelled) {
        kept += takings;
      } else {
        kept += keptOfGivenUp(booking);
        people += booking.heads;
        gst += booking.fare.gst;
      }
    }
    final dueOn = batch.end.plusDays(payoutAfterDays);
    return PayoutLine(
      batch: batch,
      trek: trek,
      company: organiser?.company ?? organiser?.name ?? 'A former organiser',
      dueOn: dueOn,
      amountInr: amount,
      people: people,
      keptInr: kept,
      gstInr: gst,
      refundedInr: refunded,
      isPaid: now.daysUntil(dueOn) < 0,
    );
  }

  final Batch batch;
  final Trek? trek;
  final String company;
  final DateTime dueOn;

  /// After refunds and without GST.
  final int amountInr;

  /// Who booked and is still coming, or came.
  final int people;

  /// What was left over from cancelled bookings and given up seats, part of [amountInr].
  final int keptInr;

  /// Collected on top, and passed on to the government.
  final int gstInr;
  final int refundedInr;
  final bool isPaid;

  String get trekName => trek?.name ?? 'A trek that is gone';

  /// From 0 on the day it leaves, over 1 when it is home, to 2 when the money
  /// goes out.
  double progressOn(DateTime now) {
    final sinceStart = -now.daysUntil(batch.start);
    if (sinceStart < 0) return 0;
    if (sinceStart < batch.days) return (sinceStart + .5) / batch.days;
    return math.min(2, 1 + (sinceStart - batch.days + 1) / payoutAfterDays);
  }
}

/// Everything the signed-in person is paid, or an admin pays out: what is on
/// its way first and soonest first, then what has been paid, latest first.
final payoutLinesProvider = Provider<List<PayoutLine>>((ref) {
  final books = ref.watch(booksProvider);
  final now = ref.watch(clockProvider)();
  final byBatch = <String, List<Booking>>{};
  for (final booking in books.bookings) {
    byBatch.putIfAbsent(booking.batchId, () => []).add(booking);
  }
  final lines = [
    for (final batch in books.batches)
      if (byBatch[batch.id] case final bookings?)
        PayoutLine.of(
          batch,
          bookings,
          trek: ref.watch(trekByIdProvider(batch.trekId)),
          organiser: ref.watch(userByIdProvider(batch.organiserId)),
          now: now,
        ),
  ].where((line) => line.amountInr > 0).toList();
  return [
    ...lines.where((line) => !line.isPaid).toList()..sort((a, b) => a.dueOn.compareTo(b.dueOn)),
    ...lines.where((line) => line.isPaid).toList()..sort((a, b) => b.dueOn.compareTo(a.dueOn)),
  ];
});

int sumOf(Iterable<PayoutLine> lines) => lines.fold(0, (sum, line) => sum + line.amountInr);

typedef PayoutMonth = ({DateTime month, int amountInr});

/// Month by month by the day the money goes out. Reaches to the last payout
/// that is known, and fills up with the past.
List<PayoutMonth> payoutMonths(List<PayoutLine> lines, DateTime now, {int months = 8}) {
  var ahead = 1;
  for (final line in lines) {
    ahead = math.max(ahead, (line.dueOn.year - now.year) * 12 + line.dueOn.month - now.month);
  }
  ahead = math.min(ahead, months - 2);
  return [
    for (var i = ahead - months + 1; i <= ahead; i++)
      () {
        final month = DateTime(now.year, now.month + i);
        return (
          month: month,
          amountInr: sumOf(
            lines.where((l) => l.dueOn.year == month.year && l.dueOn.month == month.month),
          ),
        );
      }(),
  ];
}
