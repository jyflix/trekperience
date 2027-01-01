import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  group('Lake Louise', () {
    test('no headache means no AMS, however bad the rest', () {
      const score = LakeLouise(stomach: 3, fatigue: 3, dizziness: 3);
      expect(score.total, 9);
      expect(score.hasAms, isFalse);
      expect(score.severity, AmsSeverity.none);
      expect(score.advice, contains('Tell your leader now'));
    });

    test('a headache alone is not enough until the total is three', () {
      expect(const LakeLouise(headache: 2).hasAms, isFalse);
      expect(const LakeLouise(headache: 1, fatigue: 1).hasAms, isFalse);
      expect(const LakeLouise(headache: 1, fatigue: 2).hasAms, isTrue);
      expect(const LakeLouise(headache: 3).hasAms, isTrue);
    });

    test('grades follow the published bands for every possible score', () {
      for (var h = 0; h <= 3; h++) {
        for (var s = 0; s <= 3; s++) {
          for (var f = 0; f <= 3; f++) {
            for (var d = 0; d <= 3; d++) {
              final score = LakeLouise(headache: h, stomach: s, fatigue: f, dizziness: d);
              final total = h + s + f + d;
              final expected = h == 0 || total < 3
                  ? AmsSeverity.none
                  : total <= 5
                  ? AmsSeverity.mild
                  : total <= 9
                  ? AmsSeverity.moderate
                  : AmsSeverity.severe;
              expect(score.severity, expected, reason: '$h $s $f $d');
            }
          }
        }
      }
    });

    test('tells people with severe symptoms to go down', () {
      const score = LakeLouise(headache: 3, stomach: 3, fatigue: 3, dizziness: 1);
      expect(score.severity, AmsSeverity.severe);
      expect(score.advice, startsWith('Go down now'));
    });

    test('never lets one severe symptom pass as mild', () {
      const plain = LakeLouise(headache: 1, fatigue: 2);
      const severe = LakeLouise(headache: 1, fatigue: 3);
      const moderate = LakeLouise(headache: 2, stomach: 2, fatigue: 2);
      expect([plain.severity, severe.severity], everyElement(AmsSeverity.mild));
      expect(plain.hasSevereSymptom, isFalse);
      expect(severe.hasSevereSymptom, isTrue);
      expect(severe.advice, isNot(plain.advice));
      expect(severe.advice, moderate.advice);
    });
  });

  group('needsAttention', () {
    HealthReading reading({int spo2 = 90, int pulse = 80, LakeLouise? score, int at = 3500}) =>
        HealthReading(
          id: 'hr',
          batchId: 'ba',
          participantId: 'p',
          participantName: 'P',
          spo2: spo2,
          pulse: pulse,
          score: score,
          altitudeM: at,
          at: DateTime(2026),
          byId: 'u-stanzin',
        );

    test('looks at oxygen, pulse and symptoms', () {
      expect(reading().needsAttention, isFalse);
      expect(reading(spo2: 80).needsAttention, isFalse);
      expect(reading(spo2: 79).needsAttention, isTrue);
      expect(reading(pulse: 110).needsAttention, isFalse);
      expect(reading(pulse: 111).needsAttention, isTrue);
      expect(reading(score: const LakeLouise(fatigue: 2)).needsAttention, isFalse);
      expect(reading(score: const LakeLouise(headache: 1, fatigue: 2)).needsAttention, isTrue);
    });

    test('never waits for a headache', () {
      for (final score in const [
        LakeLouise(fatigue: 3),
        LakeLouise(stomach: 3, fatigue: 3),
        LakeLouise(stomach: 1, fatigue: 1, dizziness: 1),
      ]) {
        expect(score.hasAms, isFalse);
        expect(reading(score: score).needsAttention, isTrue);
      }
    });

    test('expects more oxygen lower down, without a step', () {
      expect(reading(spo2: 88, at: 1500).needsAttention, isTrue);
      expect(reading(spo2: 90, at: 1500).needsAttention, isFalse);
      expect(reading(spo2: 82, at: 2600).needsAttention, isTrue);
      expect(reading(spo2: 82, at: 3030).needsAttention, isTrue);
      expect(reading(spo2: 82, at: 3500).needsAttention, isFalse);
      for (var at = 0; at < 6000; at += 50) {
        final here = HealthReading.lowOxygenAt(at), higher = HealthReading.lowOxygenAt(at + 50);
        expect(higher, inInclusiveRange(here - 1, here), reason: 'from $at m');
      }
    });
  });

  group('beside the others', () {
    final evening = DateTime(2027, 1, 9, 18);
    HealthReading one(String who, int spo2, {DateTime? when, int at = 3600}) => HealthReading(
      id: '$who ${when ?? evening}',
      batchId: 'ba',
      participantId: who,
      participantName: who,
      spo2: spo2,
      pulse: 80,
      altitudeM: at,
      at: when ?? evening,
      byId: 'u-stanzin',
    );
    final group = [one('a', 88), one('b', 90), one('c', 89), one('d', 90)];

    test('far below the group asks for a second look', () {
      final low = one('e', 82), fine = one('e', 85);
      expect(low.needsAttention, isFalse, reason: 'on its own 82% is not low up here');
      expect(low.among([...group, low]).isFarBelowOthers, isTrue);
      expect(low.among([...group, low]).needsAttention, isTrue);
      expect(fine.among([...group, fine]).needsAttention, isFalse);
      // Nobody is compared with themselves.
      expect(low.among([...group, low]).others, 90);
    });

    test('two others, another camp or another day are no group', () {
      final low = one('e', 82);
      expect(low.among(group.take(2)).others, isNull);
      expect(
        low.among([for (final o in group) one(o.participantId, o.spo2, at: 2900)]).others,
        isNull,
      );
      final yesterday = evening.subtract(const Duration(days: 1));
      expect(
        low.among([for (final o in group) one(o.participantId, o.spo2, when: yesterday)]).others,
        isNull,
      );
    });

    test('a fall at the same camp asks for a second look, the climb to the next does not', () {
      final noon = evening.subtract(const Duration(hours: 5));
      final now = one('e', 84);
      expect(now.among([one('e', 91, when: noon)]).hasFallen, isTrue);
      expect(now.among([one('e', 91, when: noon)]).needsAttention, isTrue);
      expect(now.among([one('e', 88, when: noon)]).hasFallen, isFalse);
      expect(now.among([one('e', 93, when: noon, at: 2900)]).hasFallen, isFalse);
      // The newest one counts, and never one from later on.
      final older = one('e', 92, when: evening.subtract(const Duration(hours: 24)));
      final later = one('e', 95, when: evening.add(const Duration(hours: 1)));
      expect(now.among([older, one('e', 86, when: noon), later]).last, 86);
    });

    test('what it is compared with is not stored', () {
      final low = one('e', 82).among(group);
      expect(low.others, isNotNull);
      expect(HealthReading.fromJson(low.toJson()).others, isNull);
    });
  });
}
