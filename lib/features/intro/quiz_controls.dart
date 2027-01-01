import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'large_text.dart';
import 'match_rules.dart';

/// One answer out of a few.
class ChoiceList<T> extends StatelessWidget {
  const ChoiceList({required this.options, required this.picked, required this.onPick, super.key});

  final Map<T, String> options;
  final T? picked;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, MapEntry(key: value, value: label)) in options.entries.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Ascend(
            order: i + 1,
            child: QuizOption(label: label, picked: value == picked, onTap: () => onPick(value)),
          ),
        ),
    ],
  );
}

/// An answer that turns to ink when it is chosen.
class QuizOption extends StatelessWidget {
  const QuizOption({
    required this.label,
    required this.picked,
    required this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final bool picked;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // In the dark a picked answer is snow white, where yellow would be lost.
    final mark = c.night ? c.surface : c.sun;
    return Pressable(
      onTap: onTap,
      selected: picked,
      depth: .02,
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.ascend,
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: picked ? c.ink : c.surface,
          borderRadius: Corners.controlAll,
          border: Border.all(color: picked ? c.ink : c.line),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 21, color: picked ? mark : c.inkSoft),
              const SizedBox(width: 11),
            ],
            Expanded(
              child: Text(label, style: Type.label.copyWith(color: picked ? c.surface : c.ink)),
            ),
            AnimatedScale(
              scale: picked ? 1 : 0,
              duration: Motion.base,
              curve: Curves.easeOutBack,
              child: Icon(Icons.check_rounded, size: 19, color: mark),
            ),
          ],
        ),
      ),
    );
  }
}

/// Twelve months, four to a row, and the season of the one that is picked.
class MonthGrid extends StatelessWidget {
  const MonthGrid({required this.month, required this.now, required this.onPick, super.key});

  final int month;

  /// The month it is today.
  final int now;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ritu = Ritu.of(month);
    final columns = largeText(context) ? 3 : 4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var row = 0; row < 12 ~/ columns; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Ascend(
              order: row + 1,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var m = row * columns + 1; m <= (row + 1) * columns; m++) ...[
                      if (m > row * columns + 1) const SizedBox(width: 9),
                      Expanded(
                        child: _Month(
                          month: m,
                          picked: m == month,
                          now: m == now,
                          onTap: () => onPick(m),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 7),
        Ascend(
          order: 4,
          child: AnimatedSwitcher(
            duration: Motion.base,
            transitionBuilder: plainFade,
            layoutBuilder: (now, before) =>
                Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
            child: Text.rich(
              key: ValueKey(ritu),
              TextSpan(
                text: ritu.devanagari,
                style: Type.hindi(20).copyWith(color: c.ink),
                children: [
                  TextSpan(
                    text: '   ${ritu.label}, ${ritu.english.toLowerCase()}',
                    style: Type.body.copyWith(color: c.inkSoft),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.month, required this.picked, required this.now, required this.onTap});

  final int month;
  final bool picked;
  final bool now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      selected: picked,
      depth: .05,
      focusRadius: Corners.controlAll,
      label: '${Format.month(month)}${now ? ', this month' : ''}',
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.ascend,
        constraints: const BoxConstraints(minHeight: 50),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: picked ? c.ink : c.surface,
          borderRadius: Corners.controlAll,
          border: Border.all(color: picked ? c.ink : (now ? c.inkFaint : c.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Format.monthShort(month),
              style: Type.label.copyWith(color: picked ? c.surface : c.ink),
            ),
            if (now)
              Text(
                'now',
                style: Type.caption.copyWith(
                  color: !picked ? c.inkSoft : (c.night ? c.surface : c.sun),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// As many wishes as you like.
class WishGrid extends StatelessWidget {
  const WishGrid({required this.picked, required this.onToggle, super.key});

  final Set<Wish> picked;
  final ValueChanged<Wish> onToggle;

  static const _icons = {
    Wish.snow: Icons.ac_unit_rounded,
    Wish.lakes: Icons.water_rounded,
    Wish.forest: Icons.forest_rounded,
    Wish.forts: Icons.fort_rounded,
    Wish.culture: Icons.temple_hindu_rounded,
    Wish.sea: Icons.sailing_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final columns = largeText(context) ? 1 : 2;
    return Column(
      children: [
        for (var row = 0; row < Wish.values.length / columns; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Ascend(
              order: row + 1,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, wish)
                        in Wish.values.skip(row * columns).take(columns).indexed) ...[
                      if (i > 0) const SizedBox(width: 9),
                      Expanded(
                        child: QuizOption(
                          label: wish.label,
                          icon: _icons[wish],
                          picked: picked.contains(wish),
                          onTap: () => onToggle(wish),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// How far along the questions we are: one small milestone for each.
class QuizProgress extends StatelessWidget {
  const QuizProgress({required this.step, required this.steps, super.key});

  /// Counted from 0.
  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      label: 'Question ${step + 1} of $steps',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < steps; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            AnimatedContainer(
              duration: Motion.settle,
              curve: Motion.ascend,
              width: 15,
              height: i == step ? 24 : 18,
              decoration: ShapeDecoration(
                color: i < step ? c.sun : (i == step ? c.ink : c.sunken),
                shape: const StoneBorder(foot: 3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
