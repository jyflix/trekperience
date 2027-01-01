import '../../domain/domain.dart';

/// The four things to ask, in the order of the score.
enum Symptom {
  headache('Headache'),
  stomach('Stomach'),
  fatigue('Tired'),
  dizziness('Dizzy');

  const Symptom(this.label);

  final String label;

  int of(LakeLouise score) => switch (this) {
    Symptom.headache => score.headache,
    Symptom.stomach => score.stomach,
    Symptom.fatigue => score.fatigue,
    Symptom.dizziness => score.dizziness,
  };
}

/// How bad, from 0 to 3.
const howBad = ['None', 'Mild', 'Moderate', 'Severe'];

/// What has been measured and asked so far of one person, before it is saved.
class CheckDraft {
  const CheckDraft({this.spo2, this.pulse, this.answers = const {}, this.note = '', this.at});

  final int? spo2;
  final int? pulse;
  final Map<Symptom, int> answers;
  final String note;

  /// When it was last touched.
  final DateTime? at;

  CheckDraft copyWith({
    int? spo2,
    int? pulse,
    Map<Symptom, int>? answers,
    String? note,
    DateTime? at,
  }) => CheckDraft(
    spo2: spo2 ?? this.spo2,
    pulse: pulse ?? this.pulse,
    answers: answers ?? this.answers,
    note: note ?? this.note,
    at: at ?? this.at,
  );

  bool get isStarted => spo2 != null || pulse != null || answers.isNotEmpty || note.isNotEmpty;

  /// All four answers, or null while one is missing. Half a score would read as
  /// a good one.
  LakeLouise? get score => answers.length < Symptom.values.length
      ? null
      : LakeLouise(
          headache: answers[Symptom.headache]!,
          stomach: answers[Symptom.stomach]!,
          fatigue: answers[Symptom.fatigue]!,
          dizziness: answers[Symptom.dizziness]!,
        );

  /// What still has to be done, as the label of a button. Null when it is ready.
  String? get missing => switch ((spo2, pulse, score)) {
    (null, null, _) => 'Set oxygen and pulse',
    (null, _, _) => 'Set the oxygen',
    (_, null, _) => 'Set the pulse',
    (_, _, null) => 'Ask the four questions',
    _ => null,
  };

  /// The reading this would become beside the [others], to see what it would
  /// flag. Anything not set yet counts as good.
  HealthReading preview(
    Participant person, {
    required int altitudeM,
    required DateTime at,
    required List<HealthReading> others,
  }) => HealthReading(
    id: '',
    batchId: '',
    participantId: person.id,
    participantName: person.name,
    spo2: spo2 ?? 100,
    pulse: pulse ?? 60,
    score: score,
    altitudeM: altitudeM,
    at: at,
    byId: '',
  ).among(others);
}
