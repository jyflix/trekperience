import 'dart:math' as math;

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

  /// Somebody has to know about this one, whatever the cause. A severe symptom
  /// gets here on its own.
  bool get isUnwell => total >= 3;

  /// One symptom at its worst calls for more care than a low total suggests.
  /// This is the app's own rule, not the paper's.
  bool get hasSevereSymptom => headache == 3 || stomach == 3 || fatigue == 3 || dizziness == 3;

  AmsSeverity get severity => switch (total) {
    _ when !hasAms => AmsSeverity.none,
    <= 5 => AmsSeverity.mild,
    <= 9 => AmsSeverity.moderate,
    _ => AmsSeverity.severe,
  };

  String get advice => switch (severity) {
    AmsSeverity.none when total == 0 =>
      'No symptoms. Keep to the height rule and check again this evening.',
    AmsSeverity.none when total >= 3 =>
      'Not altitude sickness by this score, because there is no headache, but '
          'you are unwell. Tell your leader now, do not stay alone and do not '
          'go higher. If any symptom is severe, or you get worse, go down. '
          'Check again in a few hours.',
    AmsSeverity.none =>
      'Below the mark for altitude sickness. Rest, eat and drink, and tell '
          'your leader. Do not sleep higher until you feel well. Check again '
          'in a few hours.',
    AmsSeverity.mild when !hasSevereSymptom =>
      'Do not go higher. Rest here, eat, drink, and tell your leader. Go up '
          'only when all symptoms have gone. If they get worse, go down.',
    AmsSeverity.mild || AmsSeverity.moderate =>
      'Do not go higher. Tell your leader now and do not stay alone. Go down '
          'if you are worse at any time or no better after a night.',
    AmsSeverity.severe => 'Go down now, with someone beside you. Call 112.',
  };

  /// The same for the leader, who decides for [who] and does it.
  String adviceAbout(String who) => switch (severity) {
    AmsSeverity.none when total == 0 =>
      'No symptoms. Keep to the height rule and check again this evening.',
    AmsSeverity.none when total >= 3 =>
      'Not altitude sickness by this score, because there is no headache, but '
          '$who is unwell. Do not take them higher, and let somebody stay with '
          'them. If any symptom is severe, or they get worse, take them down. '
          'Check again in a few hours.',
    AmsSeverity.none =>
      'Below the mark for altitude sickness. Let $who rest, eat and drink, '
          'and sleep no higher until they feel well. Check again in a few '
          'hours.',
    AmsSeverity.mild when !hasSevereSymptom =>
      'Do not take $who higher. Rest here, with food and water. Go up only '
          'when all their symptoms have gone. If they get worse, take them '
          'down.',
    AmsSeverity.mild || AmsSeverity.moderate =>
      'Do not take $who higher, and do not leave them alone. Take them down '
          'if they are worse at any time or no better after a night.',
    AmsSeverity.severe => 'Take $who down now, with someone beside them. Call 112.',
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
    this.others,
    this.last,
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

  /// The middle one of the readings the rest of the group had here, and what
  /// this person read here before. Null without them. They are worked out by
  /// [among] and never stored, because every check of a round changes them.
  final int? others, last;

  /// The reading below which oxygen is low for anyone at a height: 90% up to
  /// 2,500 m, one point less for every 100 m above it, and 80% from 3,500 m up.
  ///
  /// Reviews put people who have settled in above 90% up to 3,500 m, and
  /// newcomers there in the eighties. Below 80% the device is less reliable.
  static int lowOxygenAt(num altitudeM) =>
      altitudeM >= 3500 ? 80 : 90 - math.max(0, (altitudeM - 2500) / 100).round();

  /// How far apart two readings have to be to mean something: an oximeter may
  /// be four points off.
  static const clearGap = 6;

  bool get lowOxygen => spo2 < lowOxygenAt(altitudeM);

  /// Far below the others at the same camp, which says more than any fixed line.
  bool get isFarBelowOthers => others != null && others! - spo2 >= clearGap;

  /// Much lower than the last time, at the same camp.
  bool get hasFallen => last != null && last! - spo2 >= clearGap;

  bool get oxygenAsks => lowOxygen || isFarBelowOthers || hasFallen;

  bool get fastPulse => pulse > 110;

  /// Asks the leader to look again. It is a flag, not a diagnosis, and it
  /// leans towards raising one too many.
  bool get needsAttention => oxygenAsks || fastPulse || (score?.isUnwell ?? false);

  /// The same reading beside those of the whole group, [readings], in any
  /// order. Only what was measured at the same camp can be compared: within
  /// 200 m of height, in the same hours for the others, and in the last two
  /// days for the same person.
  HealthReading among(Iterable<HealthReading> readings) {
    final near = <String, HealthReading>{};
    HealthReading? before;
    for (final one in readings) {
      if (one.id == id || (one.altitudeM - altitudeM).abs() > 200) continue;
      final apart = one.at.difference(at).abs();
      if (one.participantId == participantId) {
        if (one.at.isAfter(at) || apart > const Duration(hours: 48)) continue;
        if (before == null || one.at.isAfter(before.at)) before = one;
      } else if (apart <= const Duration(hours: 3)) {
        // Whoever was measured twice counts once, with the later one.
        final known = near[one.participantId];
        if (known == null || one.at.isAfter(known.at)) near[one.participantId] = one;
      }
    }
    final numbers = [for (final one in near.values) one.spo2]..sort();
    return HealthReading(
      id: id,
      batchId: batchId,
      participantId: participantId,
      participantName: participantName,
      spo2: spo2,
      pulse: pulse,
      score: score,
      altitudeM: altitudeM,
      at: at,
      byId: byId,
      note: note,
      // Two others are not yet a group.
      others: numbers.length < 3 ? null : numbers[numbers.length ~/ 2],
      last: before?.spo2,
    );
  }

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
