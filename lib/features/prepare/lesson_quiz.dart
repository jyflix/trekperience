import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';

/// The questions of a lesson in the order they come. A wrong one goes to the
/// back of the queue, so a quiz ends with everything answered right.
class QuizRun {
  QuizRun(this.questions) : _queue = [for (var i = 0; i < questions.length; i++) i];

  final List<QuizQuestion> questions;
  final List<int> _queue;
  final _missed = <int>{};

  /// The option picked for the question on show.
  int? picked;

  bool get isOver => _queue.isEmpty;
  QuizQuestion get question => questions[_queue.first];
  bool get isRight => picked == question.answer;

  /// Whether the question on show has been here before.
  bool get isAgain => _missed.contains(_queue.first);

  /// Questions answered right by now.
  int get settled => questions.length - _queue.length + (picked != null && isRight ? 1 : 0);

  /// Questions that were right the first time. This is the score.
  int get firstTime => questions.length - _missed.length;

  /// Tells the same question coming back from a new one.
  int shown = 0;

  void pick(int option) {
    if (picked != null) return;
    picked = option;
  }

  void next() {
    if (picked == null) return;
    final now = _queue.removeAt(0);
    if (picked != questions[now].answer) {
      _missed.add(now);
      _queue.add(now);
    }
    picked = null;
    shown++;
  }
}

/// One question, its answers, and why the right one is right.
class QuestionView extends StatelessWidget {
  const QuestionView({required this.run, required this.onPick, super.key});

  final QuizRun run;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final question = run.question, picked = run.picked;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Space.gutter, 6, Space.gutter, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: Ascend.all([
          if (run.isAgain)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('Once more', style: Type.smallStrong.soft(context)),
            ),
          Semantics(
            header: true,
            child: Text(
              question.question,
              style: Type.display.ink(context).copyWith(fontSize: 26, height: 1.16),
            ),
          ),
          const SizedBox(height: 22),
          for (final (i, option) in question.options.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Option(
                option,
                state: switch (picked) {
                  null => _Answer.open,
                  _ when i == question.answer => _Answer.right,
                  _ when i == picked => _Answer.wrong,
                  _ => _Answer.other,
                },
                onTap: picked == null ? () => onPick(i) : null,
              ),
            ),
          Grow(
            duration: Motion.settle,
            child: picked == null ? const SizedBox(width: double.infinity) : _Why(run),
          ),
        ]),
      ),
    );
  }
}

enum _Answer { open, right, wrong, other }

class _Option extends StatelessWidget {
  const _Option(this.text, {required this.state, required this.onTap});

  final String text;
  final _Answer state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (ground, edge, ink, icon) = switch (state) {
      _Answer.open => (c.surface, c.line, c.ink, null),
      _Answer.right => (c.goodWash, c.good, c.ink, Icons.check_circle_rounded),
      _Answer.wrong => (c.dangerWash, c.danger, c.ink, Icons.cancel_rounded),
      _Answer.other => (c.ground, c.line, c.inkSoft, null),
    };
    return Pressable(
      onTap: onTap,
      depth: .02,
      focusRadius: Corners.controlAll,
      label: switch (state) {
        _Answer.right => '$text. The right answer',
        _Answer.wrong => '$text. Your answer, not right',
        _ => text,
      },
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.ascend,
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: ground,
          borderRadius: Corners.controlAll,
          border: Border.all(color: edge, width: state == _Answer.open ? 1.2 : 1.8),
        ),
        child: Row(
          children: [
            Expanded(child: Text(text, style: Type.bodyStrong.tint(ink))),
            if (icon != null) ...[
              const SizedBox(width: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: .3, end: 1),
                duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
                curve: Motion.ascend,
                builder: (_, t, child) => Transform.scale(scale: t, child: child),
                child: Icon(icon, color: edge, size: 25),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Why extends StatelessWidget {
  const _Why(this.run);

  final QuizRun run;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(run.isRight ? 'Right' : 'Not this time', style: Type.title.ink(context)),
          const SizedBox(height: 5),
          Text(run.question.why, style: Type.body.ink(context)),
          if (!run.isRight) ...[
            const SizedBox(height: 8),
            Text('This one comes round again at the end.', style: Type.small.soft(context)),
          ],
        ],
      ),
    ),
  );
}
