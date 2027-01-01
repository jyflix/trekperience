import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'check_draft.dart';
import 'health_rounds.dart';

/// Checks that were begun and not saved yet, so that a phone call in the middle
/// of a round costs nothing.
final checkDraftsProvider = NotifierProvider<CheckDrafts, Map<String, CheckDraft>>(CheckDrafts.new);

class CheckDrafts extends Notifier<Map<String, CheckDraft>> {
  @override
  Map<String, CheckDraft> build() {
    // They are about other people's health: gone when the leader signs out.
    ref.watch(currentUserProvider.select((user) => user?.id));
    return const {};
  }

  /// A draft belongs to one person in one round. Last evening's half-set pulse
  /// has no business in this morning's.
  static String key(HealthRound round, Participant person) =>
      '${person.id} ${round.from.toIso8601String()}';

  void change(HealthRound round, Participant person, CheckDraft Function(CheckDraft draft) edit) {
    final at = key(round, person);
    state = {...state, at: edit(state[at] ?? const CheckDraft())};
  }

  void drop(HealthRound round, Participant person) =>
      state = {...state}..remove(key(round, person));
}
