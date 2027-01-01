import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/catalog/lessons_data.dart';
import '../../data/store/prepare.dart';
import '../../domain/domain.dart';
import 'lesson_cards.dart';
import 'lesson_end.dart';
import 'lesson_quiz.dart';
import 'slope_strip.dart';

/// A lesson: cards to push up the slope, a few questions, and a painted stone.
class LessonScreen extends StatelessWidget {
  const LessonScreen({required this.lessonId, super.key});

  final String lessonId;

  @override
  Widget build(BuildContext context) {
    final at = lessons.indexWhere((lesson) => lesson.id == lessonId);
    if (at < 0) {
      return TrailPage(
        title: 'Lesson',
        children: [
          EmptyState(
            title: 'This lesson is gone',
            message: 'The others are where they always were.',
            action: 'See all lessons',
            onAction: () => context.go(Routes.learn),
          ),
        ],
      );
    }
    // Going on to the next lesson starts from its first card.
    return _Lesson(lessons[at], number: at + 1, key: ValueKey(lessonId));
  }
}

class _Lesson extends ConsumerStatefulWidget {
  const _Lesson(this.lesson, {required this.number, super.key});

  final Lesson lesson;
  final int number;

  @override
  ConsumerState<_Lesson> createState() => _LessonState();
}

class _LessonState extends ConsumerState<_Lesson> {
  int _card = 0;
  QuizRun? _quiz;
  LessonResult? _result;

  Lesson get _lesson => widget.lesson;

  void _turnTo(int card) => setState(() => _card = card);

  void _startQuiz() => setState(() => _quiz = QuizRun(_lesson.quiz));

  void _pick(int option) {
    final quiz = _quiz!;
    setState(() => quiz.pick(option));
    quiz.isRight ? Haptics.land() : Haptics.tick();
  }

  void _goOn() {
    final quiz = _quiz!..next();
    setState(() {
      if (quiz.isOver) _result = _save(quiz);
    });
  }

  LessonResult _save(QuizRun quiz) {
    final right = quiz.firstTime;
    final xp = attempt<int>(
      context,
      () => ref.read(learnProvider.notifier).complete(_lesson.id, right),
    );
    return LessonResult(
      right: right,
      of: _lesson.quiz.length,
      best: ref.read(learnProvider)[_lesson.id] ?? right,
      xp: xp ?? 0,
      saved: xp != null,
    );
  }

  /// The first lesson after this one that is still open, or before it.
  Lesson? get _next {
    final done = ref.read(learnProvider);
    final at = widget.number - 1;
    return [
      ...lessons.skip(at + 1),
      ...lessons.take(at),
    ].where((lesson) => !done.containsKey(lesson.id)).firstOrNull;
  }

  void _leave() {
    final router = GoRouter.of(context);
    router.canPop() ? router.pop() : router.go(Routes.learn);
  }

  double get _share {
    final all = _lesson.cards.length + _lesson.quiz.length;
    return switch ((_quiz, _result)) {
      (_, _?) => 1,
      (final quiz?, _) => (_lesson.cards.length + quiz.settled) / all * .97,
      _ => _card / all,
    };
  }

  String get _place => switch ((_quiz, _result)) {
    (_, _?) => 'Finished',
    (final quiz?, _) => '${quiz.settled} of ${_lesson.quiz.length} questions answered right',
    _ => 'Card ${_card + 1} of ${_lesson.cards.length}',
  };

  @override
  Widget build(BuildContext context) {
    final quiz = _quiz, result = _result;
    return PopScope(
      // Back from the first question leads to the cards, not out of the door.
      canPop: quiz == null || result != null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _quiz = null);
      },
      child: Scaffold(
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.gutter, 8, Space.gutter, 10),
                child: Row(
                  children: [
                    RoundAction(
                      icon: result == null ? Icons.arrow_back_rounded : Icons.close_rounded,
                      label: result == null ? 'Back' : 'Close',
                      onPressed: () =>
                          quiz != null && result == null ? setState(() => _quiz = null) : _leave(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: SlopeStrip(share: _share, label: '${_lesson.title}. $_place'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.base,
                switchInCurve: Motion.ascend,
                switchOutCurve: Motion.descend,
                transitionBuilder: plainFade,
                layoutBuilder: (now, before) =>
                    Stack(fit: StackFit.expand, children: [...before, ?now]),
                child: switch ((quiz, result)) {
                  (_, final result?) => LessonEnd(
                    key: const ValueKey('end'),
                    lesson: _lesson,
                    number: widget.number,
                    result: result,
                  ),
                  (final quiz?, _) => QuestionView(
                    key: ValueKey(quiz.shown),
                    run: quiz,
                    onPick: _pick,
                  ),
                  _ => Padding(
                    key: const ValueKey('cards'),
                    padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 34),
                    child: CardPile(lesson: _lesson, at: _card, onAt: _turnTo, onLast: _startQuiz),
                  ),
                },
              ),
            ),
            BottomDock(child: _action(quiz, result)),
          ],
        ),
      ),
    );
  }

  Widget _action(QuizRun? quiz, LessonResult? result) {
    if (result != null) {
      final next = _next;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SunButton(
            label: next == null ? 'Back to the trail' : 'Next: ${next.title}',
            onPressed: next == null
                ? _leave
                : () => context.pushReplacement(Routes.lesson(next.id)),
          ),
          // A small screen needs the room for the stone; there is a way out above.
          if (next != null && MediaQuery.sizeOf(context).height >= 700) ...[
            const SizedBox(height: 8),
            QuietButton(label: 'Enough for today', onPressed: _leave, expand: true),
          ],
        ],
      );
    }
    if (quiz != null) {
      return SunButton(
        label: quiz.picked != null && quiz.settled == _lesson.quiz.length
            ? 'Paint the stone'
            : 'Go on',
        onPressed: quiz.picked == null ? null : _goOn,
      );
    }
    final last = _card + 1 == _lesson.cards.length;
    return Row(
      children: [
        Grow(
          child: _card == 0
              ? const SizedBox(height: 46)
              : Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: RoundAction(
                    icon: Icons.arrow_downward_rounded,
                    label: 'The card before',
                    onPressed: () => _turnTo(_card - 1),
                  ),
                ),
        ),
        Expanded(
          child: SunButton(
            label: last ? 'Start the quiz' : 'Next card',
            icon: last ? null : Icons.arrow_upward_rounded,
            onPressed: last ? _startQuiz : () => _turnTo(_card + 1),
          ),
        ),
      ],
    );
  }
}
