import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/session.dart';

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
}

enum DeskState {
  all('All'),
  ahead('Coming up'),
  checkedIn('Checked in'),
  cancelled('Cancelled');

  const DeskState(this.label);

  final String label;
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
