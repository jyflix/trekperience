import '../../domain/models/prepare.dart';

/// Short lessons, each with a quiz.
const List<Lesson> lessons = [
  Lesson(
    id: 'altitude',
    title: 'How altitude works',
    minutes: 4,
    cards: [
      'At 3,500 m each breath carries about a third less oxygen than at the '
          'sea. Your body can adapt, but it needs nights, not hours.',
      'Above 3,000 m, try not to sleep more than 500 m higher than the night '
          'before. Take a rest day every three or four.',
      'A headache with nausea, tiredness or dizziness is altitude sickness '
          'until proven otherwise. Stop, tell your leader, do not go higher.',
    ],
    quiz: [
      QuizQuestion(
        question: 'You have a headache and feel sick at camp. What now?',
        options: [
          'Push on and sleep it off at the next camp',
          'Tell the leader and stay at this height',
          'Take a painkiller and say nothing',
        ],
        answer: 1,
        why: 'Going higher with symptoms is how mild cases turn serious.',
      ),
      QuizQuestion(
        question: 'What helps most against altitude sickness?',
        options: ['Being very fit', 'Climbing slowly', 'Hot tea'],
        answer: 1,
        why: 'Fit people climb faster, which often makes it worse.',
      ),
    ],
  ),
  Lesson(
    id: 'leave-no-trace',
    title: 'Leave only footprints',
    minutes: 3,
    cards: [
      'Carry back everything you carry in, wrappers and wet wipes included. '
          'Nothing rots quickly in the cold.',
      'Walk on the path even when it is muddy. Going around it is how a path '
          'becomes a scar.',
    ],
    quiz: [
      QuizQuestion(
        question: 'The path is one long puddle. Where do you walk?',
        options: ['Through it', 'On the grass beside it'],
        answer: 0,
        why: 'Boots dry. Meadows take decades to grow back.',
      ),
    ],
  ),
];
