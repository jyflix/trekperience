import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog/safety_data.dart';
import '../../data/store/personal_notifier.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';

/// The four questions of the Lake Louise score, in words people use in a tent.
/// The answers run from 0 to 3, as in the score: none, mild, moderate, and so
/// bad that nothing else is possible.
enum Question {
  headache('Does your head hurt?', 'Head', [
    'Not at all',
    'A little',
    'Quite a lot',
    'So badly that I can do nothing else',
  ]),
  stomach('How is your stomach?', 'Stomach', [
    'Fine, and I can eat',
    'Not hungry, or a little sick',
    'Quite sick, or I have vomited',
    'So sick that I can do nothing else',
  ]),
  fatigue('How tired or weak are you?', 'Tired or weak', [
    'Not more than usual',
    'A little',
    'Quite a lot',
    'So weak that I can do nothing else',
  ]),
  dizziness('Are you dizzy?', 'Dizzy', [
    'Not at all',
    'A little',
    'Quite a lot',
    'So dizzy that I can do nothing else',
  ]);

  const Question(this.ask, this.name, this.answers);

  final String ask;
  final String name;
  final List<String> answers;

  int of(LakeLouise score) => switch (this) {
    Question.headache => score.headache,
    Question.stomach => score.stomach,
    Question.fatigue => score.fatigue,
    Question.dizziness => score.dizziness,
  };
}

LakeLouise scoreOf(Map<Question, int> answers) => LakeLouise(
  headache: answers[Question.headache] ?? 0,
  stomach: answers[Question.stomach] ?? 0,
  fatigue: answers[Question.fatigue] ?? 0,
  dizziness: answers[Question.dizziness] ?? 0,
);

/// The signs that end the check before it has begun, word for word from
/// [Safety], each with what it can be.
final List<({String sign, RedFlag of})> firstSigns = [
  (sign: Safety.brain.signs[1], of: Safety.brain),
  (sign: Safety.brain.signs[0], of: Safety.brain),
  (sign: Safety.brain.signs[3], of: Safety.brain),
  (sign: Safety.lungs.signs[0], of: Safety.lungs),
  (sign: Safety.lungs.signs[4], of: Safety.lungs),
];

/// What a score means, before any numbers.
String headlineOf(LakeLouise score) => switch (score.severity) {
  AmsSeverity.none when score.total == 0 => 'No symptoms',
  AmsSeverity.none when score.total >= 3 => 'You are unwell',
  AmsSeverity.none => 'Below the mark',
  AmsSeverity.mild => 'This looks like mild altitude sickness',
  AmsSeverity.moderate => 'This looks like moderate altitude sickness',
  AmsSeverity.severe => 'Go down now',
};

/// Somebody has to know about this one.
bool isUnwell(LakeLouise score) => score.hasAms || score.total >= 3 || score.hasSevereSymptom;

/// One check, kept so that the next can say whether it is getting worse.
class SymptomCheck {
  const SymptomCheck({
    required this.at,
    required this.score,
    this.altitudeM,
    this.isEarly = false,
    this.spo2,
    this.pulse,
  });

  factory SymptomCheck.fromJson(Json j) => SymptomCheck(
    at: j.instant('at'),
    score: LakeLouise.fromJson(j.object('score') ?? const {}),
    altitudeM: j.wholeOrNull('altitudeM'),
    isEarly: j.flag('isEarly'),
    spo2: j.wholeOrNull('spo2'),
    pulse: j.wholeOrNull('pulse'),
  );

  final DateTime at;
  final LakeLouise score;

  /// Only from a walk that is being tracked.
  final int? altitudeM;

  /// Less than six hours at this height, when the score means little.
  final bool isEarly;
  final int? spo2;
  final int? pulse;

  SymptomCheck withReading({required int spo2, required int pulse}) => SymptomCheck(
    at: at,
    score: score,
    altitudeM: altitudeM,
    isEarly: isEarly,
    spo2: spo2,
    pulse: pulse,
  );

  Json toJson() => {
    'at': writeInstant(at),
    'score': score.toJson(),
    'altitudeM': altitudeM,
    'isEarly': isEarly,
    'spo2': spo2,
    'pulse': pulse,
  };
}

/// This person's own checks, newest first. They stay on this phone.
final symptomChecksProvider = NotifierProvider<SymptomChecks, List<SymptomCheck>>(
  SymptomChecks.new,
);

class SymptomChecks extends PersonalNotifier<List<SymptomCheck>> {
  static const _keep = 20;

  @override
  String get topic => 'symptomChecks';

  @override
  List<SymptomCheck> seed() => const [];

  @override
  List<SymptomCheck> decode(Object json) =>
      json is List ? readObjects(json, SymptomCheck.fromJson) : const [];

  @override
  Object encode(List<SymptomCheck> value) => [for (final check in value) check.toJson()];

  void add(SymptomCheck check) => state = [check, ...state].take(_keep).toList();

  /// Puts the oximeter's numbers to the check that was just made.
  void measure({required int spo2, required int pulse}) =>
      state = [state.first.withReading(spo2: spo2, pulse: pulse), ...state.skip(1)];

  /// Forgets all but the latest.
  void keepLast() => state = state.take(1).toList();
}
