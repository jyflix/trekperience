import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/catalog/training_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/prepare/climb_plan.dart';
import 'package:trekperience/features/prepare/learn_screen.dart';
import 'package:trekperience/features/prepare/lesson_art.dart';
import 'package:trekperience/features/prepare/lesson_quiz.dart';
import 'package:trekperience/features/prepare/lesson_screen.dart';
import 'package:trekperience/features/prepare/packing_plan.dart';
import 'package:trekperience/features/prepare/packing_screen.dart';
import 'package:trekperience/features/prepare/permit_check.dart';
import 'package:trekperience/features/prepare/permits_screen.dart';
import 'package:trekperience/features/prepare/prep_road.dart';
import 'package:trekperience/features/prepare/prepare_screen.dart';
import 'package:trekperience/features/prepare/training_screen.dart';

import '../support/app.dart';

Trek trekOf(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

Set<String> weeksDone(Iterable<int> numbers) => {
  for (final week in ClimbPlan.weeks)
    if (numbers.contains(week.number))
      for (final session in week.sessions) session.key,
};

List<int> numbersOf(List<ClimbWeek> weeks) => [for (final week in weeks) week.number];

/// Brings [what] to where a finger can reach it, clear of headers and docks.
Future<void> reach(WidgetTester tester, Finder what) async {
  await tester.scrollUntilVisible(what, 160, scrollable: find.byType(Scrollable).first);
  await tester.pump();
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await letSettle(tester, 1);
}

Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await letSettle(tester);
}

/// Her trek begins six days after the demo world does. Here it is still three
/// weeks away.
class _TwoWeeksEarlier extends TodayNotifier {
  @override
  DateTime build() => super.build().plusDays(-15);
}

void main() {
  setUpAll(loadFonts);

  group('The training plan', () {
    test('without a trip every week is open, in order', () {
      final plan = ClimbPlan(const {});
      expect(numbersOf(plan.route), [1, 2, 3, 4, 5, 6, 7, 8]);
      expect(plan.weeksLeft, isNull);
      expect(plan.spareDays, isNull);
      expect(plan.daysOf(plan.now), isNull);
      expect(plan.missed, isEmpty);
    });

    test('three weeks before a trip: two weeks of work, then the soft one', () {
      final plan = ClimbPlan(const {}, daysToGo: 21);
      expect(numbersOf(plan.route), [1, 2, 8]);
      expect(numbersOf(plan.missed), [3, 4, 5, 6, 7]);
      expect(plan.daysOf(ClimbPlan.weeks[0]), (from: 0, to: 6));
      expect(plan.daysOf(ClimbPlan.last), (from: 14, to: 20));
      expect(plan.daysOf(ClimbPlan.weeks[4]), isNull);
    });

    test('three weeks before a trip, with the first two done', () {
      final plan = ClimbPlan(weeksDone([1, 2]), daysToGo: 21);
      expect(numbersOf(plan.route), [3, 4, 8]);
      expect(plan.now.number, 3);
      expect(numbersOf(plan.missed), [5, 6, 7]);
    });

    test('plenty of time leaves days to spare', () {
      expect(ClimbPlan(const {}, daysToGo: 70).spareDays, 14);
      expect(ClimbPlan(const {}, daysToGo: 56).spareDays, 0);
    });

    test('the last week is all there is time for in the last week', () {
      final plan = ClimbPlan(const {}, daysToGo: 5);
      expect(numbersOf(plan.route), [8]);
      expect(plan.daysOf(ClimbPlan.last), (from: 0, to: 4));
    });

    test('everything done stands on the summit', () {
      final plan = ClimbPlan(weeksDone([1, 2, 3, 4, 5, 6, 7, 8]));
      expect(plan.isComplete, isTrue);
      expect(plan.standing, ClimbPlan.steps);
    });

    test('every session has a tick of its own', () {
      final keys = [
        for (final week in ClimbPlan.weeks)
          for (final session in week.sessions) session.key,
      ];
      expect(keys.toSet(), hasLength(keys.length));
      expect(keys, hasLength(trainingPlan.expand((week) => week.sessions).length));
    });
  });

  test('the road moves on with the days', () {
    expect(PrepRoad.at(300), 0);
    expect(PrepRoad.at(56), 0);
    expect(PrepRoad.at(21), 1);
    expect(PrepRoad.at(10), 2);
    expect(PrepRoad.at(1), 3);
    expect(PrepRoad.at(0), 4);
    expect(PrepRoad.at(-2), 4);
    for (var day = 1; day < 90; day++) {
      expect(PrepRoad.at(day), lessThanOrEqualTo(PrepRoad.at(day - 1)));
    }
  });

  group('The weight', () {
    const boots = GearItem(
      id: 'boots',
      name: 'Boots',
      category: GearCategory.feet,
      why: '',
      grams: 1200,
      essential: true,
      worn: true,
    );
    const bag = GearItem(
      id: 'rucksack',
      name: 'Rucksack',
      category: GearCategory.tech,
      why: '',
      grams: 1800,
    );
    const bottles = GearItem(
      id: 'bottles',
      name: 'Bottles',
      category: GearCategory.eat,
      why: '',
      grams: 300,
      essential: true,
    );

    test('leaves out what you wear and what nobody weighed', () {
      final plan = PackPlan(
        const [boots, bag, bottles],
        const Packing(
          packed: {'boots', 'rucksack', 'mine'},
          custom: [CustomItem(id: 'mine', name: 'Ukulele')],
        ),
      );
      expect(plan.carriedGrams, 1800);
      expect(plan.wornGrams, 1200);
      expect(plan.withWaterGrams, 1800);
      expect(plan.ready, isFalse);
    });

    test('counts the water once the bottles are in', () {
      final plan = PackPlan(const [
        boots,
        bag,
        bottles,
      ], const Packing(packed: {'boots', 'rucksack', 'bottles'}));
      expect(plan.withWaterGrams, plan.carriedGrams + 2000);
      expect(plan.ready, isTrue);
    });
  });

  group('Packing', () {
    testWidgets('a tap packs, a second one unpacks, and it is remembered', (tester) async {
      final container = await pumpScreen(tester, const PackingScreen(trekId: 'brahmatal'));
      final item = container.read(packPlanProvider('brahmatal')).left.first;
      Set<String> packed() => container.read(packingProvider('brahmatal')).packed;

      await reach(tester, find.text(item.name));
      await tester.tap(find.text(item.name));
      await letSettle(tester);
      expect(packed(), contains(item.id));

      // Read again from what was written down.
      container.invalidate(packingProvider('brahmatal'));
      await letSettle(tester);
      expect(packed(), contains(item.id));

      await reach(tester, find.text(item.name));
      await tester.tap(find.text(item.name));
      await letSettle(tester);
      expect(packed(), isNot(contains(item.id)));
    });

    testWidgets('your own things go on the list and off again', (tester) async {
      final container = await pumpScreen(tester, const PackingScreen(trekId: 'brahmatal'));
      List<String> own() => [
        for (final item in container.read(packingProvider('brahmatal')).custom) item.name,
      ];
      final before = own().length;

      await reach(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Harmonica');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await letSettle(tester);
      expect(own(), contains('Harmonica'));
      expect(find.text('Harmonica'), findsOneWidget);

      await reach(tester, find.text('Harmonica'));
      await tester.tap(
        find.byWidgetPredicate((w) => w is RoundAction && w.label == 'Take Harmonica off the list'),
      );
      await letSettle(tester);
      expect(own(), hasLength(before));
      await press(tester, 'Undo');
      expect(own(), contains('Harmonica'));
    });
  });

  group('Permits', () {
    PermitCheck check(String id, [Set<String> done = const {}]) =>
        PermitCheck(trekOf(id), done, month: 1);

    test('a trek with none asks for nothing', () {
      final none = check('gokarna-coast');
      expect(none.needsNone, isTrue);
      expect(none.allSorted, isTrue);
      expect(none.standing, 'No permit needed');
    });

    test('several are counted one by one', () {
      final trek = catalogTreks.firstWhere((trek) => check(trek.id).everyone.length > 1);
      final all = check(trek.id);
      expect(all.left, all.everyone.length);
      final one = check(trek.id, {all.everyone.first.name});
      expect(one.left, all.everyone.length - 1);
      expect(one.allSorted, isFalse);
      expect(check(trek.id, {for (final ask in all.everyone) ask.name}).allSorted, isTrue);
    });

    testWidgets('ticking them one after the other opens the barrier', (tester) async {
      final trek = catalogTreks.firstWhere((trek) => check(trek.id).everyone.length > 1);
      final container = await pumpScreen(tester, PermitsScreen(trekId: trek.id));
      for (final ask in check(trek.id).everyone) {
        await reach(tester, find.text(ask.name));
        await tester.tap(find.text(ask.name));
        await letSettle(tester, 3);
      }
      final done = container.read(permitsDoneProvider(trek.id));
      expect(check(trek.id, done).allSorted, isTrue);
    });

    testWidgets('a trek with none says so', (tester) async {
      await pumpScreen(tester, const PermitsScreen(trekId: 'gokarna-coast'));
      expect(find.text('No permit needed'), findsWidgets);
    });
  });

  group('Prepare', () {
    testWidgets('six days before, the road leads to packing', (tester) async {
      await pumpScreen(tester, const PrepareScreen());
      await tester.tap(find.byType(SunButton));
      await letSettle(tester);
      expect(pushed.single, Routes.packing('brahmatal'));
    });

    testWidgets('without a trip there is a trek to pick', (tester) async {
      final container = await pumpScreen(tester, const PrepareScreen(), as: 'u-ishaan');
      expect(find.text('What are you getting ready for?'), findsWidgets);
      container.read(pickedTrekProvider.notifier).pick('brahmatal');
      await letSettle(tester);
      expect(find.text('What are you getting ready for?'), findsNothing);
      expect(container.read(prepStateProvider)!.trip, isNull);
    });

    testWidgets('a closed trek says so and offers no packing', (tester) async {
      final container = await pumpScreen(tester, const PrepareScreen());
      container.read(pickedTrekProvider.notifier).pick('chadar');
      await letSettle(tester);
      await tester.tap(find.byType(SunButton));
      await letSettle(tester);
      expect(pushed.single, Routes.trek('chadar'));
    });
  });

  group('Training', () {
    testWidgets('a session counts once it is ticked', (tester) async {
      final container = await pumpScreen(tester, const TrainingScreen(), as: 'u-ishaan');
      final first = ClimbPlan(container.read(trainingProvider)).now.sessions.first;
      await reach(tester, find.text(first.session.title));
      await tester.tap(find.text(first.session.title));
      await letSettle(tester);
      expect(container.read(trainingProvider), contains(first.key));
    });

    testWidgets('three weeks before a trip it is honest about what will not fit', (tester) async {
      final container = await pumpScreen(
        tester,
        const TrainingScreen(),
        overrides: [todayProvider.overrideWith(_TwoWeeksEarlier.new)],
      );
      final state = container.read(prepStateProvider)!;
      expect(state.daysToGo, 21);
      await reach(tester, find.textContaining('3 weeks to'));
      expect(find.textContaining('it will not all fit'), findsOneWidget);
    });

    testWidgets('two walks in week seven are ticked apart', (tester) async {
      final container = await pumpScreen(tester, const TrainingScreen(), as: 'u-ishaan');
      for (var i = 0; i < 6; i++) {
        await tester.tap(
          find.byWidgetPredicate((w) => w is RoundAction && w.label == 'The week after'),
        );
        await letSettle(tester);
      }
      await reach(tester, find.text('Second day walk'));
      await tester.tap(find.text('Second day walk'));
      await letSettle(tester);
      final plan = ClimbPlan(container.read(trainingProvider));
      expect(plan.doneIn(ClimbPlan.weeks[6]), 1);
    });
  });

  group('A lesson', () {
    final lesson = lessons.first;
    String right(int i) => lesson.quiz[i].options[lesson.quiz[i].answer];
    String wrong(int i) => lesson.quiz[i].options[(lesson.quiz[i].answer + 1) % 3];

    Future<void> readAll(WidgetTester tester) async {
      for (var i = 1; i < lesson.cards.length; i++) {
        await press(tester, 'Next card');
      }
      await press(tester, 'Start the quiz');
    }

    testWidgets('from the first card to a saved score, with one wrong answer', (tester) async {
      final container = await pumpScreen(tester, LessonScreen(lessonId: lesson.id), as: 'u-ishaan');
      final xp = container.read(currentUserProvider)!.xp;
      await readAll(tester);

      await press(tester, wrong(0));
      expect(find.text('Not this time'), findsOneWidget);
      expect(find.text(lesson.quiz[0].why), findsOneWidget);
      // One answer is all you get.
      await press(tester, right(0));
      expect(find.text('Not this time'), findsOneWidget);
      await press(tester, 'Go on');

      for (var i = 1; i < lesson.quiz.length; i++) {
        await press(tester, right(i));
        expect(find.text('Right'), findsOneWidget);
        await press(tester, 'Go on');
      }

      expect(container.read(learnProvider), isNot(contains(lesson.id)));
      expect(find.text('Once more'), findsOneWidget);
      await press(tester, right(0));
      await press(tester, 'Paint the stone');

      final score = lesson.quiz.length - 1;
      expect(container.read(learnProvider)[lesson.id], score);
      expect(container.read(currentUserProvider)!.xp, xp + Xp.lesson + score * Xp.rightAnswer);
      expect(find.text('$score'), findsOneWidget);

      await press(tester, 'Next: ${lessons[1].title}');
      expect(pushed.single, Routes.lesson(lessons[1].id));
    });

    testWidgets('a card is pushed up, and pulled back down', (tester) async {
      await pumpScreen(tester, LessonScreen(lessonId: lesson.id));
      final cards = find.textContaining(lesson.cards.first);
      await tester.fling(cards, const Offset(0, -260), 900);
      await letSettle(tester);
      expect(find.bySemanticsLabel(RegExp('Card 2 of')), findsOneWidget);
      await tester.fling(find.textContaining(lesson.cards[1]), const Offset(0, 260), 900);
      await letSettle(tester);
      expect(find.bySemanticsLabel(RegExp('Card 1 of')), findsOneWidget);
      // A nudge is not enough.
      await tester.timedDrag(cards, const Offset(0, -50), const Duration(milliseconds: 600));
      await letSettle(tester);
      expect(find.bySemanticsLabel(RegExp('Card 1 of')), findsOneWidget);
    });

    testWidgets('a score that cannot be kept leaves the stone bare', (tester) async {
      final container = await pumpScreen(tester, LessonScreen(lessonId: lesson.id), as: 'u-pankaj');
      await readAll(tester);
      for (var i = 0; i < lesson.quiz.length; i++) {
        await press(tester, right(i));
        await tester.tap(find.byType(SunButton));
        await letSettle(tester);
      }
      expect(container.read(learnProvider), isNot(contains(lesson.id)));
      expect(find.text('Your score could not be saved.'), findsOneWidget);
    });

    test('a wrong question waits at the back until it is right', () {
      final run = QuizRun(lesson.quiz);
      final first = run.question;
      run
        ..pick((first.answer + 1) % 3)
        ..next();
      expect(run.question, isNot(first));
      for (var i = 1; i < lesson.quiz.length; i++) {
        run
          ..pick(run.question.answer)
          ..next();
      }
      expect(run.question, first);
      expect(run.isAgain, isTrue);
      // Wrong again: it costs nothing more, and comes back once more.
      run
        ..pick((first.answer + 1) % 3)
        ..next();
      expect(run.isOver, isFalse);
      run
        ..pick(first.answer)
        ..next();
      expect(run.isOver, isTrue);
      expect(run.firstTime, lesson.quiz.length - 1);
    });

    test('every lesson has a drawing', () {
      for (final lesson in lessons) {
        expect(
          [for (var i = 0; i < lesson.cards.length; i++) ?LessonArt.of(lesson.id, i)],
          isNotEmpty,
          reason: lesson.id,
        );
      }
    });
  });

  group('Every screen stands', () {
    final screens = <String, Widget Function()>{
      'prepare': PrepareScreen.new,
      'packing': () => const PackingScreen(trekId: 'brahmatal'),
      'permits': () => const PermitsScreen(trekId: 'triund'),
      'training': TrainingScreen.new,
      'learn': LearnScreen.new,
      for (final lesson in lessons) lesson.id: () => LessonScreen(lessonId: lesson.id),
      'packing, gone': () => const PackingScreen(trekId: 'gone'),
      'permits, gone': () => const PermitsScreen(trekId: 'gone'),
      'lesson, gone': () => const LessonScreen(lessonId: 'gone'),
    };
    const people = [null, 'u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir', 'u-pankaj'];

    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets(name, (tester) async {
        for (final person in people) {
          await pumpScreen(tester, screen(), as: person);
          expect(tester.takeException(), isNull, reason: '$person');
        }
        await pumpScreen(tester, screen(), dark: true);
        expect(tester.takeException(), isNull, reason: 'in the dark');
        await pumpScreen(tester, screen(), size: const Size(320, 640), textScale: 1.6, still: true);
        expect(tester.takeException(), isNull, reason: 'on a small phone');
        final page = find.byType(Scrollable);
        if (page.evaluate().isEmpty) return;
        for (var i = 0; i < 12; i++) {
          await tester.drag(page.first, const Offset(0, -400), warnIfMissed: false);
          await letSettle(tester, 1);
          expect(tester.takeException(), isNull, reason: 'scrolled on a small phone');
        }
      });
    }

    testWidgets('a way out of what is gone', (tester) async {
      await pumpScreen(tester, const LessonScreen(lessonId: 'gone'));
      await press(tester, 'See all lessons');
      expect(pushed.single, Routes.learn);
    });
  });
}
