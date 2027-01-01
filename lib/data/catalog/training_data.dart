import '../../domain/models/prepare.dart';

/// Getting fit for the hills, week by week.
const List<TrainingWeek> trainingPlan = [
  TrainingWeek(
    week: 1,
    focus: 'Start moving',
    sessions: [
      TrainingSession(
        id: 'w1-walk',
        title: 'Brisk walk',
        detail: 'Forty minutes at a pace where you can talk but not sing.',
        minutes: 40,
        kind: TrainingKind.cardio,
      ),
      TrainingSession(
        id: 'w1-squats',
        title: 'Squats and calf raises',
        detail: 'Three rounds of fifteen each.',
        minutes: 20,
        kind: TrainingKind.strength,
      ),
      TrainingSession(
        id: 'w1-stretch',
        title: 'Hips and hamstrings',
        detail: 'Hold each stretch for thirty seconds.',
        minutes: 15,
        kind: TrainingKind.mobility,
      ),
    ],
  ),
  TrainingWeek(
    week: 2,
    focus: 'Add height',
    sessions: [
      TrainingSession(
        id: 'w2-stairs',
        title: 'Stairs',
        detail: 'Twenty floors up at a steady pace, lift down.',
        minutes: 30,
        kind: TrainingKind.cardio,
      ),
      TrainingSession(
        id: 'w2-hike',
        title: 'Weekend hill',
        detail: 'Eight kilometres with a five-kilo bag.',
        minutes: 150,
        kind: TrainingKind.hike,
      ),
    ],
  ),
];
