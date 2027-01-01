import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/store/studio_draft.dart';
import 'studio_check.dart';

/// What every page of the studio is given: the draft, and how to change it.
typedef Change = void Function(StudioDraft Function(StudioDraft draft) next);

/// A question with its answer under it. Sits closer to the answer than to the
/// question before.
class Ask extends StatelessWidget {
  const Ask(this.question, {required this.child, this.why, this.top = 26, super.key});

  final String question;

  /// One line, where the question alone may not be clear.
  final String? why;
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(question, style: Type.heading.ink(context))),
        if (why case final why?) ...[
          const SizedBox(height: 3),
          Text(why, style: Type.small.soft(context)),
        ],
        const SizedBox(height: 11),
        child,
      ],
    ),
  );
}

/// What the page still lacks, in words. Said quietly and at the end: nobody
/// has done anything wrong by not being finished.
class StillMissing extends StatelessWidget {
  const StillMissing(this.gaps, {super.key});

  final List<StudioGap> gaps;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: gaps.isEmpty
          ? Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 21, color: c.good),
                const SizedBox(width: 9),
                Expanded(
                  child: Text('This page is complete.', style: Type.smallStrong.ink(context)),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Still to do here', style: Type.smallStrong.ink(context)),
                const SizedBox(height: 4),
                for (final gap in gaps) GapLine(gap.words),
              ],
            ),
    );
  }
}

/// One thing to do, with a small ring to fill.
class GapLine extends StatelessWidget {
  const GapLine(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.circle_outlined, size: 15, color: context.palette.inkFaint),
        ),
        const SizedBox(width: 9),
        Expanded(child: Text(words, style: Type.small.soft(context))),
      ],
    ),
  );
}

/// A whole or a decimal number typed by hand, with its unit at the end.
class NumberEntry extends StatelessWidget {
  const NumberEntry({
    required this.label,
    required this.initial,
    required this.onChanged,
    required this.unit,
    this.decimals = false,
    this.help,
    super.key,
  });

  final String label, unit;
  final num? initial;
  final ValueChanged<double?> onChanged;
  final bool decimals;
  final String? help;

  @override
  Widget build(BuildContext context) => Entry(
    label: label,
    help: help,
    initial: switch (initial) {
      null => '',
      final n when n == n.roundToDouble() => '${n.round()}',
      final n => '$n',
    },
    keyboard: TextInputType.numberWithOptions(decimal: decimals),
    formatters: [
      FilteringTextInputFormatter.allow(RegExp(decimals ? r'[0-9.]' : '[0-9]')),
      LengthLimitingTextInputFormatter(decimals ? 5 : 4),
    ],
    suffix: Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Center(widthFactor: 1, child: Text(unit, style: Type.small.soft(context))),
    ),
    onChanged: (typed) => onChanged(double.tryParse(typed)),
  );
}

/// Two fields side by side, or one under the other when the letters are large.
class Pair extends StatelessWidget {
  const Pair(this.first, this.second, {super.key});

  final Widget first, second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 250
        ? Column(children: [first, const SizedBox(height: 16), second])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ),
  );
}

/// Choices that wrap onto as many lines as they need.
class Chips<T> extends StatelessWidget {
  const Chips({
    required this.options,
    required this.isPicked,
    required this.label,
    required this.onTap,
    this.icon,
    super.key,
  });

  final Iterable<T> options;
  final bool Function(T option) isPicked;
  final String Function(T option) label;
  final ValueChanged<T> onTap;
  final IconData? Function(T option)? icon;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final option in options)
        PickChip(
          label: label(option),
          icon: icon?.call(option),
          picked: isPicked(option),
          onTap: () => onTap(option),
        ),
    ],
  );
}
