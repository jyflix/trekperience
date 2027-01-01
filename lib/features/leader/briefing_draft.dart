import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/json.dart';
import 'drafts.dart';

/// A briefing that is being written: the hours on the wheel, what goes into the
/// daypack, and the words.
class BriefingDraft {
  const BriefingDraft({
    required this.at,
    required this.start,
    required this.turn,
    required this.carry,
    required this.words,
    required this.own,
  });

  /// When it was last touched.
  final DateTime at;
  final DateTime start;

  /// Null follows the start.
  final DateTime? turn;
  final Set<String> carry;

  /// Added to the plan.
  final String words;

  /// The whole note in the leader's own wording. Null while the plan writes it.
  final String? own;
}

/// Briefings that were begun and not pinned yet, by [BriefingDrafts.keyOf].
final briefingDraftsProvider = NotifierProvider<BriefingDrafts, Map<String, BriefingDraft>>(
  BriefingDrafts.new,
);

class BriefingDrafts extends Drafts<BriefingDraft> {
  @override
  String get topic => 'half-briefings';

  /// The first day can be written long before the trek.
  @override
  Duration get keptFor => const Duration(days: 7);

  @override
  DateTime touchedAt(BriefingDraft draft) => draft.at;

  @override
  BriefingDraft read(Json json) => BriefingDraft(
    at: json.instant('at'),
    start: json.instant('start'),
    turn: json.instantOrNull('turn'),
    carry: {...json.texts('carry')},
    words: json.text('words'),
    own: json.textOrNull('own'),
  );

  @override
  Json write(BriefingDraft draft) => {
    'at': writeInstant(draft.at),
    'start': writeInstant(draft.start),
    'turn': draft.turn == null ? null : writeInstant(draft.turn!),
    'carry': [...draft.carry],
    'words': draft.words,
    'own': draft.own,
  };

  /// By the date and not only the day's number: a batch may move to other days.
  static String keyOf(String batchId, DateTime date) => '$batchId ${writeDate(date)}';
}
