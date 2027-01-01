import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import 'sample.dart';

void main() {
  const superb = Fitness(run5kMinutes: 18, activeDays: 7, highestSleptM: 5500, longestWalkKm: 60);
  Trek graded(Difficulty difficulty) => ridge.copyWith(difficulty: difficulty);

  test('holds first-timers back on hard treks, however fit they are', () {
    for (final difficulty in [Difficulty.difficult, Difficulty.expert]) {
      final score = ReadinessScore.forTrek(person(fitness: superb), graded(difficulty));
      expect(score.score, lessThanOrEqualTo(90));
      expect(score.isReady, isFalse);
      expect(score.weeksToReady, greaterThan(0));
    }
  });

  test('lets experienced and fit people through', () {
    final score = ReadinessScore.forTrek(
      person(experience: Experience.seasoned, fitness: superb),
      graded(Difficulty.expert),
    );
    expect(score.score, 100);
    expect(score.weeksToReady, 0);
    expect(score.label, 'Ready');
  });

  test('treats missing answers as bad ones', () {
    final blank = ReadinessScore.forTrek(person(), ridge);
    final told = ReadinessScore.forTrek(
      person(fitness: const Fitness(run5kMinutes: 40, activeDays: 2, longestWalkKm: 5)),
      ridge,
    );
    expect(blank.score, lessThan(told.score));
    expect(blank.score, lessThan(50));
  });

  test('never goes down when someone gets fitter or more experienced', () {
    var last = 0;
    for (final fitness in const [
      Fitness(),
      Fitness(activeDays: 2, longestWalkKm: 4),
      Fitness(activeDays: 3, longestWalkKm: 8, run5kMinutes: 40),
      Fitness(activeDays: 5, longestWalkKm: 15, run5kMinutes: 33, highestSleptM: 2800),
      superb,
    ]) {
      final score = ReadinessScore.forTrek(person(fitness: fitness), ridge).score;
      expect(score, greaterThanOrEqualTo(last));
      last = score;
    }
    int scoreOf(Experience experience) =>
        ReadinessScore.forTrek(person(experience: experience, fitness: superb), ridge).score;
    expect(scoreOf(Experience.first), lessThanOrEqualTo(scoreOf(Experience.few)));
    expect(scoreOf(Experience.few), lessThanOrEqualTo(scoreOf(Experience.seasoned)));
  });

  test('marks sleeping much higher than ever before', () {
    final high = ridge.copyWith(
      itinerary: const [
        TrekDay(day: 1, title: '', km: 5, hours: 4, fromM: 3000, toM: 4300),
        TrekDay(day: 2, title: '', km: 5, hours: 4, fromM: 4300, toM: 3000),
      ],
      waypoints: const [],
      days: 2,
    );
    int altitude(int slept) => ReadinessScore.forTrek(
      person(fitness: Fitness(highestSleptM: slept)),
      high,
    ).parts.firstWhere((part) => part.label == 'Altitude').score;
    expect(altitude(0), lessThan(50));
    expect(altitude(4100), 100);
  });

  test('explains every part and stays within bounds', () {
    for (final experience in Experience.values) {
      for (final difficulty in Difficulty.values) {
        for (final fitness in const [Fitness(), superb]) {
          final result = ReadinessScore.forTrek(
            person(experience: experience, fitness: fitness),
            graded(difficulty),
          );
          expect(result.score, inInclusiveRange(0, 100));
          for (final part in result.parts) {
            expect(part.score, inInclusiveRange(0, 100));
            expect(part.hint, isNotEmpty);
          }
        }
      }
    }
  });
}
