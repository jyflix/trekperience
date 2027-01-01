import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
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
      ? 'All ${batch.capacity} seats sold'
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
          leader: switch (batch.leaderId) {
            null => null,
            final id => _activeLeader(ref.watch(userByIdProvider(id))),
          },
        ),
  ];
});

AppUser? _activeLeader(AppUser? user) =>
    user != null && user.role == Role.leader && !user.suspended ? user : null;

/// One of the organiser's own batches. Null for anybody else's.
final departureProvider = Provider.family<Departure?, String>((ref, batchId) {
  for (final departure in ref.watch(departuresProvider)) {
    if (departure.batch.id == batchId) return departure;
  }
  return null;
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

  String get reportTime => reportTimeInWords(reportAt);
}

/// "06:30" as "6:30 am".
String reportTimeInWords(String time) {
  final parts = time.split(':');
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return Format.time(DateTime(2000, 1, 1, int.tryParse(parts.first) ?? 6, minute));
}

/// "today", "tomorrow", "in 22 days", "5 days ago".
String whenInWords(int days) => switch (days) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  < 0 => '${-days} days ago',
  _ => 'in $days days',
};
