import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/session.dart';
import '../../domain/domain.dart';
import 'departures.dart';

/// Which bookings the desk shows. Kept outside the screen so a batch can send
/// the organiser to its own bookings, and so a search survives a look at
/// another tab.
@immutable
class DeskFilter {
  const DeskFilter({this.query = '', this.batchId, this.state = DeskState.all});

  final String query;

  /// Null shows every batch.
  final String? batchId;
  final DeskState state;

  bool get isEmpty => query.trim().isEmpty && batchId == null && state == DeskState.all;

  /// The bookings that are left, in the order given.
  List<DeskEntry> of(Iterable<DeskEntry> entries) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    return [
      for (final entry in entries)
        if ((batchId == null || entry.booking.batchId == batchId) &&
            state.fits(entry) &&
            words.every(entry.searchText.contains))
          entry,
    ];
  }
}

enum DeskState {
  all('All'),
  ahead('Coming up'),
  checkedIn('Checked in'),
  completed('Completed'),
  cancelled('Cancelled');

  const DeskState(this.label);

  final String label;

  bool fits(DeskEntry entry) => switch (this) {
    all => true,
    ahead => !entry.booking.isCancelled && entry.departure.isAhead,
    checkedIn => entry.booking.status == BookingStatus.checkedIn,
    completed => entry.booking.status == BookingStatus.completed,
    cancelled => entry.booking.isCancelled,
  };
}

/// A booking and the batch it is on.
@immutable
class DeskEntry {
  const DeskEntry({required this.booking, required this.departure, this.booker});

  final Booking booking;
  final Departure departure;

  /// The account that paid. Null when it is gone.
  final AppUser? booker;

  /// What people read out on the phone: a name, a code, the trek.
  String get searchText => [
    booking.code,
    booker?.name ?? '',
    for (final person in booking.people) person.name,
    departure.trek.name,
  ].join(' ').toLowerCase();
}

final deskFilterProvider = NotifierProvider<DeskFilterNotifier, DeskFilter>(DeskFilterNotifier.new);

class DeskFilterNotifier extends Notifier<DeskFilter> {
  @override
  DeskFilter build() {
    // Another person's search is none of this one's business.
    ref.watch(sessionProvider.select((session) => session.userId));
    return const DeskFilter();
  }

  void search(String query) =>
      state = DeskFilter(query: query, batchId: state.batchId, state: state.state);

  void showBatch(String? batchId) =>
      state = DeskFilter(query: state.query, batchId: batchId, state: state.state);

  void showState(DeskState next) =>
      state = DeskFilter(query: state.query, batchId: state.batchId, state: next);

  /// Everything about one batch and nothing else.
  void only(String batchId) => state = DeskFilter(batchId: batchId);

  void clear() => state = const DeskFilter();
}
