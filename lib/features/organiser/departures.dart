import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// A batch with what its organiser always wants to know beside it: the trek,
/// the seats sold and who leads.
@immutable
class Departure {
  const Departure({required this.batch, required this.trek, required this.heads, this.leader});

  final Batch batch;
  final Trek trek;

  /// People who booked in the app. [sold] adds the seats sold outside it.
  final int heads;

  /// Null when nobody leads it, or the person who did no longer can.
  final AppUser? leader;

  int get sold => batch.offlineSeats + heads;

  int get left => math.max(0, batch.capacity - sold);

  double get share => batch.capacity == 0 ? 0 : math.min(1, sold / batch.capacity);

  /// Has not set off yet.
  bool get isAhead => batch.status == BatchStatus.open;

  bool get isOut => batch.status == BatchStatus.onTrail;

  bool get needsLeader => isAhead && leader == null;

  String get dates => Format.range(batch.start, batch.end);

  /// "9 of 14 seats sold", or that it is full.
  String get seatsInWords => left == 0
      ? (batch.capacity == 1 ? 'The only seat is sold' : 'All ${batch.capacity} seats sold')
      : sold == 0
      ? 'None of ${batch.capacity} seats sold yet'
      : '$sold of ${batch.capacity} seats sold';
}

/// Every batch of the signed-in organiser, soonest first, past ones included.
final departuresProvider = Provider<List<Departure>>((ref) {
  return [
    for (final batch in ref.watch(myBatchesProvider))
      if (ref.watch(trekByIdProvider(batch.trekId)) case final trek?)
        Departure(
          batch: batch,
          trek: trek,
          heads: ref.watch(headsProvider(batch.id)),
          leader: ref.watch(activeLeaderProvider(batch.leaderId)),
        ),
  ];
});

/// One of the organiser's own batches. Null for anybody else's.
final departureProvider = Provider.family<Departure?, String>((ref, batchId) {
  for (final departure in ref.watch(departuresProvider)) {
    if (departure.batch.id == batchId) return departure;
  }
  return null;
});

/// Why nobody can take a seat on a trek at the moment although it is open to
/// walk. Somebody else has switched that off, so selling has to wait.
enum SalesStop {
  paused,
  bookingClosed;

  /// "Brahmatal is paused."
  String title(Trek trek) => switch (this) {
    paused => '${trek.name} is paused',
    bookingClosed => 'Booking is closed for everyone',
  };

  String get detail => switch (this) {
    paused => 'Nobody can book it until it is opened again.',
    bookingClosed => 'Nobody can take a seat until an admin opens it again.',
  };
}

final bookingOpenProvider = Provider<bool>(
  (ref) => ref.watch(flagsProvider.select((flags) => flags.bookingOpen)),
);

/// What stands in the way of selling seats on a trek, or null when nothing
/// does.
final salesStopProvider = Provider.family<SalesStop?, String>(
  (ref, trekId) => ref.watch(trekByIdProvider(trekId))?.status == TrekStatus.paused
      ? SalesStop.paused
      : ref.watch(bookingOpenProvider)
      ? null
      : SalesStop.bookingClosed,
);

/// [batches] dates ahead that cannot be sold. When booking is closed for
/// everyone, [trek] is only the first of them.
typedef StoppedSale = ({Trek trek, SalesStop stop, int batches});

extension StoppedSaleWords on StoppedSale {
  bool stopsSaleOf(Departure d) => stop == SalesStop.bookingClosed || trek.id == d.trek.id;

  String get inWords =>
      '${stop.detail} ${batches == 1 ? 'Your batch goes ahead unless you call it off.' : 'Your $batches batches go ahead unless you call them off.'}';
}

/// The treks with batches ahead that nobody can book, each with the reason.
/// When booking is closed for everyone that is said once, without a trek.
final stoppedSalesProvider = Provider<List<StoppedSale>>((ref) {
  final ahead = <String, List<Departure>>{};
  for (final d in ref.watch(departuresProvider)) {
    if (d.isAhead && !d.trek.isClosed) (ahead[d.trek.id] ??= []).add(d);
  }
  final paused = [
    for (final own in ahead.values)
      if (ref.watch(salesStopProvider(own.first.trek.id)) == SalesStop.paused)
        (trek: own.first.trek, stop: SalesStop.paused, batches: own.length),
  ];
  final all = ahead.values.expand((own) => own);
  return [
    if (all.isNotEmpty && !ref.watch(bookingOpenProvider))
      (trek: all.first.trek, stop: SalesStop.bookingClosed, batches: all.length),
    ...paused,
  ];
});

/// The batch that keeps [leaderId] away on the days of [start] and after, or
/// null when they are free. The store applies the same rule; this one can be
/// asked before there is a batch.
Batch? clashFor(
  String leaderId, {
  required DateTime start,
  required int days,
  required Iterable<Batch> among,
  String? except,
}) {
  final end = start.plusDays(days - 1);
  for (final other in among) {
    if (other.id != except &&
        other.leaderId == leaderId &&
        !other.isOver &&
        end.daysUntil(other.start) <= 0 &&
        start.daysUntil(other.end) >= 0) {
      return other;
    }
  }
  return null;
}

/// Says why someone is not free. Which trek they walk for another organiser is
/// that organiser's business, so it is left out.
String clashInWords(AppUser leader, Batch clash, {required String? myId, required Trek? trek}) {
  final when = clash.days == 1 ? 'on ${Format.range(clash.start, clash.end)}' : clash.datesInWords;
  return clash.organiserId == myId && trek != null
      ? '${leader.firstName} is on ${trek.name} $when.'
      : '${leader.firstName} is with another organiser $when.';
}

extension BatchDates on Batch {
  /// "from 15 to 19 Jan", to go inside a sentence.
  String get datesInWords => start.month == end.month && start.year == end.year
      ? 'from ${start.day} to ${Format.range(end, end)}'
      : 'from ${Format.range(start, start)} to ${Format.range(end, end)}';

  String get reportTime => Format.time(reportsAt);
}

/// "today", "tomorrow", "in 22 days", "5 days ago".
String whenInWords(int days) => switch (days) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  < 0 => '${-days} days ago',
  _ => 'in $days days',
};
