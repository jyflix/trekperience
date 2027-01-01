import '../json.dart';

enum AmsSeverity {
  none('No AMS'),
  mild('Mild'),
  moderate('Moderate'),
  severe('Severe');

  const AmsSeverity(this.label);

  final String label;
}

/// The 2018 Lake Louise score for acute mountain sickness.
///
/// Four symptoms, each 0 (none) to 3 (severe). Without a headache it is not
/// AMS by definition, however high the rest add up. Sleep was dropped from the
/// score in the 2018 revision.
class LakeLouise {
  const LakeLouise({this.headache = 0, this.stomach = 0, this.fatigue = 0, this.dizziness = 0});

  final int headache;
  final int stomach;
  final int fatigue;
  final int dizziness;

  int get total => headache + stomach + fatigue + dizziness;

  bool get hasAms => headache >= 1 && total >= 3;

  AmsSeverity get severity => switch (total) {
    _ when !hasAms => AmsSeverity.none,
    <= 5 => AmsSeverity.mild,
    <= 9 => AmsSeverity.moderate,
    _ => AmsSeverity.severe,
  };

  String get advice => switch (severity) {
    AmsSeverity.none when total == 0 =>
      'No symptoms. Keep a slow pace, drink water and check again tonight.',
    AmsSeverity.none when total >= 3 =>
      'This does not score as altitude sickness, but you are not well. Rest, '
          'tell your leader and check again in a few hours.',
    AmsSeverity.none =>
      'Not altitude sickness by this score. Rest, eat, drink and check again '
          'in a few hours.',
    AmsSeverity.mild =>
      'Stop climbing. Rest at this height, tell your leader, and go higher '
          'only when the symptoms are gone.',
    AmsSeverity.moderate =>
      'Do not go any higher. Tell your leader now. If you are not clearly '
          'better in a few hours, go down.',
    AmsSeverity.severe =>
      'Go down now, with someone beside you. Do not wait for morning. Tell '
          'your leader and get medical help.',
  };

  /// Worth showing under any result: these mean swelling of the brain or
  /// fluid in the lungs, which the score does not measure.
  static const redFlags =
      'Confusion, stumbling, or breathlessness at rest: go down at once, '
      'whatever the score says.';

  Json toJson() => {
    'headache': headache,
    'stomach': stomach,
    'fatigue': fatigue,
    'dizziness': dizziness,
  };

  factory LakeLouise.fromJson(Json j) => LakeLouise(
    headache: j.whole('headache').clamp(0, 3),
    stomach: j.whole('stomach').clamp(0, 3),
    fatigue: j.whole('fatigue').clamp(0, 3),
    dizziness: j.whole('dizziness').clamp(0, 3),
  );

  @override
  bool operator ==(Object other) =>
      other is LakeLouise &&
      other.headache == headache &&
      other.stomach == stomach &&
      other.fatigue == fatigue &&
      other.dizziness == dizziness;

  @override
  int get hashCode => Object.hash(headache, stomach, fatigue, dizziness);
}

/// One person, one check, during a leader's health round.
class HealthReading {
  const HealthReading({
    required this.id,
    required this.batchId,
    required this.participantId,
    required this.participantName,
    required this.spo2,
    required this.pulse,
    this.score,
    required this.altitudeM,
    required this.at,
    required this.byId,
    this.note = '',
  });

  final String id;
  final String batchId;
  final String participantId;
  final String participantName;

  /// Oxygen saturation, percent.
  final int spo2;

  /// Beats a minute, at rest.
  final int pulse;
  final LakeLouise? score;
  final int altitudeM;
  final DateTime at;

  /// The leader who took it.
  final String byId;
  final String note;

  /// Under 80% is low even for a high camp. Lower down the body has no excuse,
  /// so the line sits at 90%.
  bool get lowOxygen => spo2 < (altitudeM < 2500 ? 90 : 80);

  bool get fastPulse => pulse > 110;

  /// Asks the leader to look again. It is a flag, not a diagnosis, and it
  /// leans towards raising one too many.
  bool get needsAttention => lowOxygen || fastPulse || (score?.hasAms ?? false);

  Json toJson() => {
    'id': id,
    'batchId': batchId,
    'participantId': participantId,
    'participantName': participantName,
    'spo2': spo2,
    'pulse': pulse,
    'score': score?.toJson(),
    'altitudeM': altitudeM,
    'at': writeInstant(at),
    'byId': byId,
    'note': note,
  };

  factory HealthReading.fromJson(Json j) => HealthReading(
    id: j.text('id'),
    batchId: j.text('batchId'),
    participantId: j.text('participantId'),
    participantName: j.text('participantName'),
    spo2: j.whole('spo2'),
    pulse: j.whole('pulse'),
    score: switch (j.object('score')) {
      final score? => LakeLouise.fromJson(score),
      null => null,
    },
    altitudeM: j.whole('altitudeM'),
    at: j.instant('at'),
    byId: j.text('byId'),
    note: j.text('note'),
  );
}
