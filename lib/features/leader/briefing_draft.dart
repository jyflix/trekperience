import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/session.dart';

/// A briefing that is being written: the hours on the wheel, what goes into the
/// daypack, and the words.
class BriefingDraft {
  const BriefingDraft({
    required this.start,
    required this.turn,
    required this.carry,
    required this.words,
    required this.own,
  });

  final DateTime start;

  /// Null follows the start.
  final DateTime? turn;
  final Set<String> carry;

  /// Added to the plan.
  final String words;

  /// The whole note in the leader's own wording. Null while the plan writes it.
  final String? own;
}

/// Briefings that were begun and not pinned yet, by [BriefingDrafts.key], so
/// that looking up the weather in between costs nothing. They are more than the
/// words that `unsentProvider` keeps, or they would wait there.
final briefingDraftsProvider = NotifierProvider<BriefingDrafts, Map<String, BriefingDraft>>(
  BriefingDrafts.new,
);

class BriefingDrafts extends Notifier<Map<String, BriefingDraft>> {
  @override
  Map<String, BriefingDraft> build() {
    // Another account on this phone does not find them.
    ref.watch(sessionProvider.select((session) => session.userId));
    return const {};
  }

  static String key(String batchId, int day) => '$batchId $day';

  void keep(String key, BriefingDraft draft) => state = {...state, key: draft};

  void drop(String key) => state = {...state}..remove(key);
}
