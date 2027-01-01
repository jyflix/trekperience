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
      expect(reading(score: const LakeLouise(fatigue: 3)).needsAttention, isFalse);
      expect(reading(score: const LakeLouise(headache: 1, fatigue: 2)).needsAttention, isTrue);
    });

    test('expects more oxygen lower down', () {
      expect(reading(spo2: 88, at: 1500).needsAttention, isTrue);
      expect(reading(spo2: 90, at: 1500).needsAttention, isFalse);
    });
  });
}
