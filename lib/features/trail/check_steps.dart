import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/catalog/safety_data.dart';
import 'symptom_check.dart';

/// Any one of these, and there is nothing left to ask.
class SignsStep extends StatelessWidget {
  const SignsStep({required this.onSign, required this.onNone, super.key});

  final ValueChanged<RedFlag> onSign;
  final VoidCallback onNone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Any of these?', style: Type.display.ink(context)),
      const SizedBox(height: 6),
      Text('In yourself, or in the person you are checking.', style: Type.body.soft(context)),
      const SizedBox(height: 16),
      for (final (:where, :flag) in dangerSigns) ...[
        Semantics(header: true, child: Text(where, style: Type.heading.ink(context))),
        const SizedBox(height: 8),
        for (final sign in flag.signs) ...[
          BigAnswer(label: sign, isLow: true, onTap: () => onSign(flag)),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
      ],
      // At the end of the list and not in a dock, so that nobody says "none"
      // to a sign they have not scrolled to.
      SunButton(label: 'None of these', onPressed: onNone),
      const SizedBox(height: 24),
      Text('Not sure about the walking?', style: Type.heading.ink(context)),
      const SizedBox(height: 2),
      Text(Safety.walkTest, style: Type.body.soft(context)),
      const SizedBox(height: 18),
      Text(Safety.symptomCheckIsNot, style: Type.small.soft(context)),
    ],
  );
}

/// Whether the score can mean anything yet.
class HoursStep extends StatelessWidget {
  const HoursStep({required this.onPicked, super.key});

  final void Function({required bool isEarly}) onPicked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('How long have you been at this height?', style: Type.display.ink(context)),
      const SizedBox(height: 18),
      BigAnswer(
        label: '6 hours or more',
        icon: Icons.hourglass_bottom_rounded,
        onTap: () => onPicked(isEarly: false),
      ),
      const SizedBox(height: 10),
      BigAnswer(
        label: 'Less than 6 hours',
        icon: Icons.hourglass_top_rounded,
        onTap: () => onPicked(isEarly: true),
      ),
      const SizedBox(height: 18),
      Text(Safety.waitBeforeScoring, style: Type.body.soft(context)),
    ],
  );
}

/// One symptom, four answers, each as big as a glove.
class QuestionStep extends StatelessWidget {
  const QuestionStep({
    required this.question,
    required this.picked,
    required this.onPicked,
    super.key,
  });

  final Question question;
  final int? picked;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(question.ask, style: Type.display.ink(context)),
      const SizedBox(height: 18),
      for (final (level, words) in question.answers.indexed) ...[
        BigAnswer(
          label: words,
          level: level,
          picked: picked == level,
          onTap: () => onPicked(level),
        ),
        const SizedBox(height: 10),
      ],
    ],
  );
}

/// A whole row to press.
class BigAnswer extends StatelessWidget {
  const BigAnswer({
    required this.label,
    required this.onTap,
    this.icon,
    this.level,
    this.picked,
    this.isLow = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// 0 to 3, drawn as a climb.
  final int? level;
  final bool? picked;

  /// One of a long list, so a little lower and in a quieter voice.
  final bool isLow;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final isPicked = picked ?? false;
    final ink = isPicked ? c.onSun : c.ink;
    return Pressable(
      onTap: onTap,
      depth: .02,
      label: label,
      selected: picked,
      focusRadius: Corners.cardAll,
      child: AnimatedContainer(
        duration: Motion.quick,
        constraints: BoxConstraints(minHeight: isLow ? 54 : 68),
        padding: EdgeInsets.fromLTRB(18, isLow ? 9 : 12, 16, isLow ? 9 : 12),
        decoration: BoxDecoration(
          color: isPicked ? c.sun : c.surface,
          borderRadius: Corners.cardAll,
        ),
        child: Row(
          children: [
            Expanded(child: Text(label, style: (isLow ? Type.bodyStrong : Type.heading).tint(ink))),
            if (!isLow) const SizedBox(width: 14),
            if (level case final level?)
              CustomPaint(
                size: const Size(34, 26),
                painter: _ClimbPainter(level, ink, ink.withValues(alpha: .2)),
              )
            else if (icon case final icon?)
              Icon(icon, size: 26, color: ink)
            // In large letters the long words need all of the row.
            else if (MediaQuery.textScalerOf(context).scale(1) < 1.3)
              Icon(Icons.chevron_right_rounded, size: 22, color: c.inkSoft),
          ],
        ),
      ),
    );
  }
}

/// Three steps up, as many of them filled as the answer is bad.
class _ClimbPainter extends CustomPainter {
  const _ClimbPainter(this.level, this.ink, this.faint);

  final int level;
  final Color ink, faint;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 4.0;
    final wide = (size.width - gap * 2) / 3;
    for (var i = 0; i < 3; i++) {
      final high = size.height * (i + 1) / 3;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * (wide + gap), size.height - high, wide, high),
          const Radius.circular(3),
        ),
        Paint()..color = i < level ? ink : faint,
      );
    }
  }

  @override
  bool shouldRepaint(_ClimbPainter old) =>
      old.level != level || old.ink != ink || old.faint != faint;
}
