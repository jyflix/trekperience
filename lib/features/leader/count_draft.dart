import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/json.dart';
import 'drafts.dart';

/// A headcount that was begun and not noted yet: who has been seen, or how many.
class CountDraft {
  const CountDraft({required this.at, this.byTaps = false, this.seen = const {}, this.taps = 0});

  /// When it was last touched.
  final DateTime at;

  /// Whether they only count, and do not go by the names.
  final bool byTaps;
  final Set<String> seen;
  final int taps;
}

/// Half-made counts, by batch.
final countDraftsProvider = NotifierProvider<CountDrafts, Map<String, CountDraft>>(CountDrafts.new);

class CountDrafts extends Drafts<CountDraft> {
  @override
  String get topic => 'half-counts';

  /// People move about. After this long everybody is looked at again.
  @override
  Duration get keptFor => const Duration(minutes: 15);

  @override
  DateTime touchedAt(CountDraft draft) => draft.at;

  @override
  CountDraft read(Json json) => CountDraft(
    at: json.instant('at'),
    byTaps: json.flag('byTaps'),
    seen: {...json.texts('seen')},
    taps: json.whole('taps'),
  );

  @override
  Json write(CountDraft draft) => {
    'at': writeInstant(draft.at),
    'byTaps': draft.byTaps,
    'seen': [...draft.seen],
    'taps': draft.taps,
  };

  /// What was begun on [batchId] a moment ago, or null. Once a count has been
  /// noted, [lastCount], older beginnings do not matter any more.
  CountDraft? of(String batchId, {DateTime? lastCount}) {
    final draft = state[batchId];
    if (draft == null || now.difference(draft.at) >= keptFor) return null;
    return lastCount != null && !draft.at.isAfter(lastCount) ? null : draft;
  }

  void keep(String batchId, {required bool byTaps, required Set<String> seen, required int taps}) =>
      seen.isEmpty && taps == 0
      ? drop(batchId)
      : put(batchId, CountDraft(at: now, byTaps: byTaps, seen: {...seen}, taps: taps));
}
