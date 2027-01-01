import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/domain/dates.dart';
import 'package:trekperience/features/prepare/learn_screen.dart';
import 'package:trekperience/features/prepare/lesson_art.dart';
import 'package:trekperience/features/prepare/lesson_screen.dart';
import 'package:trekperience/features/prepare/packing_screen.dart';
import 'package:trekperience/features/prepare/permits_screen.dart';
import 'package:trekperience/features/prepare/prep_road.dart';
import 'package:trekperience/features/prepare/prepare_screen.dart';
import 'package:trekperience/features/prepare/training_screen.dart';

import '../support/app.dart';

const _small = Size(320, 640);

Future<void> frames(WidgetTester tester, String name, List<int> at) async {
  var now = 0;
  for (final ms in at) {
    while (now < ms) {
      await tester.pump(const Duration(milliseconds: 20));
      now += 20;
    }
    await shoot(tester, '${name}_$ms');
  }
}

void packEssentials(ProviderContainer container, String trek, {int butLast = 0}) {
  final list = container.read(packingListProvider(trek)).where((g) => g.essential).toList();
  final packing = container.read(packingProvider(trek).notifier);
  final done = container.read(packingProvider(trek)).packed;
  for (final gear in list.take(list.length - butLast)) {
    if (!done.contains(gear.id)) packing.toggle(gear.id);
  }
}

/// Top, then further and further down.
Future<void> pages(WidgetTester tester, String name, {int count = 2, double by = 560}) async {
  await shoot(tester, name);
  for (var i = 1; i < count; i++) {
    await tester.dragFrom(tester.getCenter(find.byType(Scaffold).first), Offset(0, -by));
    await letSettle(tester);
    await shoot(tester, '${name}_down$i');
  }
}

/// Three weeks before her trek, not six days.
class _TwoWeeksEarlier extends TodayNotifier {
  @override
  DateTime build() => super.build().plusDays(-15);
}

void main() {
  setUpAll(loadFonts);

  final screens = <String, (Widget Function(), String, int)>{
    'prepare': (PrepareScreen.new, 'u-ananya', 3),
    'prepare_none': (PrepareScreen.new, 'u-ishaan', 2),
    'prepare_packing': (() => const PackingScreen(trekId: 'brahmatal'), 'u-ananya', 3),
    'prepare_packing_new': (() => const PackingScreen(trekId: 'triund'), 'u-ishaan', 2),
    'prepare_permits': (() => const PermitsScreen(trekId: 'triund'), 'u-ananya', 3),
    'prepare_training': (TrainingScreen.new, 'u-ananya', 3),
    'prepare_learn': (LearnScreen.new, 'u-ananya', 3),
  };
  for (final MapEntry(key: name, value: (screen, person, count)) in screens.entries) {
    testWidgets(name, (tester) async {
      await pumpScreen(tester, screen(), as: person);
      await pages(tester, name, count: count);
      await pumpScreen(tester, screen(), as: person, dark: true);
      await pages(tester, '${name}_dark', count: count);
      await pumpScreen(tester, screen(), as: person, size: _small, textScale: 1.6, still: true);
      await pages(tester, '${name}_small', count: count + 1, by: 400);
    });
  }

  testWidgets('prepare for a closed trek, and far ahead', (tester) async {
    final container = await pumpScreen(tester, const PrepareScreen());
    container.read(pickedTrekProvider.notifier).pick('chadar');
    await letSettle(tester);
    await shoot(tester, 'prepare_closed');
    container.read(pickedTrekProvider.notifier).pick('gokarna-coast');
    await letSettle(tester);
    await shoot(tester, 'prepare_nodate');
    await pumpScreen(
      tester,
      const PrepareScreen(),
      overrides: [todayProvider.overrideWith(_TwoWeeksEarlier.new)],
    );
    await shoot(tester, 'prepare_early');
  });

  testWidgets('packing, a thing on its way and the lid', (tester) async {
    final container = await pumpScreen(tester, const PackingScreen(trekId: 'brahmatal'));
    packEssentials(container, 'brahmatal', butLast: 1);
    await letSettle(tester, 3);
    await shoot(tester, 'prepare_packing_almost');
    packEssentials(container, 'brahmatal');
    await frames(tester, 'prepare_packing_last', [300, 700, 1100, 2400]);
  });

  testWidgets('permits, the barrier', (tester) async {
    await pumpScreen(tester, const PermitsScreen(trekId: 'brahmatal'));
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -120));
    await letSettle(tester);
    await tester.tap(find.text('Forest entry permit'));
    await tester.pump();
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 300));
    await frames(tester, 'prepare_permit_up', [400, 1100, 3200]);
    await pumpScreen(tester, const PermitsScreen(trekId: 'chadar'), dark: true);
    await shoot(tester, 'prepare_permits_chadar');
    await pumpScreen(tester, const PermitsScreen(trekId: 'gokarna-coast'));
    await shoot(tester, 'prepare_permits_gokarna');
  });

  testWidgets('training, a step up', (tester) async {
    await pumpScreen(tester, const TrainingScreen(), as: 'u-ishaan');
    await shoot(tester, 'prepare_training_new');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -260));
    await letSettle(tester);
    await tester.tap(find.text('30 min').first);
    await frames(tester, 'prepare_training_hop', [200, 500]);
  });

  testWidgets('learn, all done', (tester) async {
    final container = await pumpScreen(tester, const LearnScreen());
    for (final lesson in lessons) {
      container.read(learnProvider.notifier).complete(lesson.id, lesson.quiz.length);
    }
    await frames(tester, 'prepare_learn_walk', [1500]);
    await letSettle(tester, 4);
    await shoot(tester, 'prepare_learn_done');
  });

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await letSettle(tester);
  }

  testWidgets('a lesson, all the way', (tester) async {
    final lesson = lessons.first;
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id), as: 'u-ishaan');
    await shoot(tester, 'prepare_lesson_first');
    final push = await tester.startGesture(const Offset(200, 500));
    for (var i = 0; i < 12; i++) {
      await push.moveBy(const Offset(0, -14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'prepare_lesson_push');
    await push.up();
    await letSettle(tester, 6);
    await shoot(tester, 'prepare_lesson_drawing');
    await tap(tester, 'Next card');
    await tap(tester, 'Next card');
    await tap(tester, 'Start the quiz');
    final first = lesson.quiz.first;
    await tap(tester, first.options[(first.answer + 1) % 3]);
    await shoot(tester, 'prepare_lesson_wrong');
    await tap(tester, 'Go on');
    for (final question in [...lesson.quiz.skip(1), first]) {
      await tap(tester, question.options[question.answer]);
      if (question != first) await tap(tester, 'Go on');
    }
    await tester.tap(find.text('Paint the stone'));
    await frames(tester, 'prepare_lesson_paint', [1200, 3600]);
  });

  testWidgets('a lesson on a small phone in the dark', (tester) async {
    final lesson = lessons[3];
    await pumpScreen(
      tester,
      LessonScreen(lessonId: lesson.id),
      size: _small,
      textScale: 1.6,
      still: true,
      dark: true,
    );
    await shoot(tester, 'prepare_lesson_small_card');
    for (var i = 1; i < lesson.cards.length; i++) {
      await tap(tester, 'Next card');
    }
    await tap(tester, 'Start the quiz');
    for (final (i, question) in lesson.quiz.indexed) {
      await tap(tester, question.options[question.answer]);
      if (i == 0) await shoot(tester, 'prepare_lesson_small_quiz');
      await tap(tester, i + 1 == lesson.quiz.length ? 'Paint the stone' : 'Go on');
    }
    await shoot(tester, 'prepare_lesson_small_end');
  });

  for (final dark in [false, true]) {
    testWidgets('every drawing, ${dark ? 'in the dark' : 'by day'}', (tester) async {
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => Material(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final lesson in lessons)
                  for (var i = 0; i < lesson.cards.length; i++)
                    if (LessonArt.of(lesson.id, i) case final art?)
                      SizedBox(width: 320, child: LessonArtView(art)),
              ],
            ),
          ),
        ),
        dark: dark,
        still: true,
        size: const Size(1320, 620),
      );
      await shoot(tester, 'prepare_drawings${dark ? '_dark' : ''}');
    });
  }
}
