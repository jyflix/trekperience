import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import 'check_draft.dart';
import 'health_rounds.dart';

/// Checks that were begun and not saved yet, by participant, so that a phone call
/// in the middle of a round costs nothing.
final checkDraftsProvider = NotifierProvider<CheckDrafts, Map<String, CheckDraft>>(CheckDrafts.new);

class CheckDrafts extends Notifier<Map<String, CheckDraft>> {
  @override
  Map<String, CheckDraft> build() {
    // They are about other people's health: gone when the leader signs out.
    ref.watch(currentUserProvider.select((user) => user?.id));
    return const {};
  }

  /// [draft] for somebody who opens the round at [opened]. Last evening's half-set
  /// pulse has no business in this morning's round, but one from just before four
  /// does in the one that is due since.
  static CheckDraft fresh(CheckDraft? draft, DateTime opened) {
    final at = draft?.at;
    return at == null || opened.difference(at) > HealthRound.overtime ? const CheckDraft() : draft!;
  }

  void change(String personId, DateTime opened, CheckDraft Function(CheckDraft draft) edit) =>
      state = {
        ...state,
        personId: edit(fresh(state[personId], opened)).copyWith(at: ref.read(clockProvider)()),
      };

  void drop(String personId) => state = {...state}..remove(personId);
}
