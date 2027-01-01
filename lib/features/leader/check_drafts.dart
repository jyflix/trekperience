import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/json.dart';
import 'check_draft.dart';
import 'drafts.dart';
import 'health_rounds.dart';

/// Checks that were begun and not saved yet, by participant.
final checkDraftsProvider = NotifierProvider<CheckDrafts, Map<String, CheckDraft>>(CheckDrafts.new);

class CheckDrafts extends Drafts<CheckDraft> {
  @override
  String get topic => 'half-checks';

  /// As long as a page may lie open on one round. They are about other people's
  /// health and do not stay longer.
  @override
  Duration get keptFor => const Duration(hours: 12);

  @override
  DateTime touchedAt(CheckDraft draft) => draft.at ?? DateTime(0);

  @override
  CheckDraft read(Json json) {
    final answers = json.object('answers') ?? const {};
    return CheckDraft(
      spo2: json.wholeOrNull('spo2'),
      pulse: json.wholeOrNull('pulse'),
      answers: {
        for (final symptom in Symptom.values)
          if (answers.wholeOrNull(symptom.name) case final bad?) symptom: bad.clamp(0, 3),
      },
      note: json.text('note'),
      at: json.instant('at'),
    );
  }

  @override
  Json write(CheckDraft draft) => {
    'spo2': draft.spo2,
    'pulse': draft.pulse,
    'answers': {
      for (final MapEntry(key: symptom, :value) in draft.answers.entries) symptom.name: value,
    },
    'note': draft.note,
    'at': writeInstant(touchedAt(draft)),
  };

  /// [draft] for somebody who opens the round at [opened]. Last evening's half-set
  /// pulse has no business in this morning's round, but one from just before four
  /// does in the one that is due since.
  static CheckDraft fresh(CheckDraft? draft, DateTime opened) {
    final at = draft?.at;
    return at == null || opened.difference(at) > HealthRound.overtime ? const CheckDraft() : draft!;
  }

  void change(String personId, DateTime opened, CheckDraft Function(CheckDraft draft) edit) =>
      put(personId, edit(fresh(state[personId], opened)).copyWith(at: now));
}
