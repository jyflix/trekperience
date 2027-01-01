import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/approvals.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'needs.dart';

/// Where a trek stands for the organiser who walks it. The order is the order
/// of the list: what needs them first.
enum CatalogueState { sentBack, inReview, onSale, noDates, paused, closed }

/// One of the organiser's treks: one they listed, or one they have run.
@immutable
class CatalogueEntry {
  const CatalogueEntry({
    required this.trek,
    required this.departures,
    required this.isOwn,
    this.approval,
  });

  final Trek trek;

  /// Their own batches on it, soonest first, past ones included.
  final List<Departure> departures;

  /// They listed it themselves, so they may pause it.
  final bool isOwn;

  /// The latest request to list it, where there was one.
  final Approval? approval;

  List<Departure> get ahead => [
    for (final departure in departures)
      if (departure.isAhead) departure,
  ];

  /// Everybody who booked with them on this trek and did not cancel.
  int get people => departures.fold(0, (sum, departure) => sum + departure.heads);

  CatalogueState get state => switch (trek.status) {
    TrekStatus.rejected => CatalogueState.sentBack,
    TrekStatus.inReview => CatalogueState.inReview,
    TrekStatus.paused => CatalogueState.paused,
    TrekStatus.live when trek.isClosed => CatalogueState.closed,
    TrekStatus.live => ahead.isEmpty ? CatalogueState.noDates : CatalogueState.onSale,
  };

  bool get canOpenBatch => state == CatalogueState.onSale || state == CatalogueState.noDates;
}

final catalogueProvider = Provider<List<CatalogueEntry>>((ref) {
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];
  Trek? trekOf(String id) => ref.watch(trekByIdProvider(id));
  final requests = {
    for (final listing in listingsOf(ref.watch(myApprovalsProvider), trekOf))
      listing.trek.id: listing.approval,
  };
  final byTrek = <String, List<Departure>>{};
  for (final departure in ref.watch(departuresProvider)) {
    byTrek.putIfAbsent(departure.trek.id, () => []).add(departure);
  }
  final entries = [
    for (final trek in ref.watch(treksProvider))
      if (trek.organiserId == me.id || byTrek.containsKey(trek.id) || requests.containsKey(trek.id))
        CatalogueEntry(
          trek: trek,
          departures: byTrek[trek.id] ?? const [],
          isOwn: trek.organiserId == me.id,
          approval: requests[trek.id],
        ),
  ];
  return entries..sort((a, b) {
    if (a.state != b.state) return a.state.index - b.state.index;
    final first = a.ahead.firstOrNull?.batch.start, second = b.ahead.firstOrNull?.batch.start;
    return first == null || second == null
        ? a.trek.name.compareTo(b.trek.name)
        : first.compareTo(second);
  });
});
