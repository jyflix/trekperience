import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/ui/controls.dart';
import '../../domain/domain.dart';

/// What the answers below mean for a trek they have in mind. It moves with
/// every answer, so nobody has to guess what the questions are for.
class ReadyFor extends StatelessWidget {
  const ReadyFor({required this.trek, required this.user, super.key});

  final Trek trek;

  /// Them, as the page would save them now.
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final score = ReadinessScore.forTrek(user, trek);
    final weakest = score.parts.reduce((a, b) => b.score < a.score ? b : a);
    return Row(
      children: [
        RingGauge(
          value: score.score / 100,
          size: 84,
          color: score.isReady ? c.good : c.sun,
          semanticsLabel: 'Readiness ${score.score} of 100',
          child: MediaQuery.withNoTextScaling(
            child: RollingNumber(score.score, style: Type.figure(29).ink(context)),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${score.label} for ${trek.name}', style: Type.heading.ink(context)),
              const SizedBox(height: 3),
              AnimatedSwitcher(
                duration: Motion.base,
                transitionBuilder: plainFade,
                layoutBuilder: (now, before) =>
                    Stack(alignment: Alignment.topLeft, children: [...before, ?now]),
                child: Text(
                  _word(score, weakest),
                  key: ValueKey(_word(score, weakest)),
                  style: Type.small.soft(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _word(ReadinessScore score, ReadinessPart weakest) =>
    score.isReady ? 'That is your fitness. Weather and access are another matter.' : weakest.hint;

/// The four figures a readiness is worked out from.
class FitnessLines extends ConsumerWidget {
  const FitnessLines({required this.fitness, required this.onChanged, super.key});

  final Fitness fitness;
  final ValueChanged<Fitness> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = fitness.run5kMinutes;
    return Column(
      children: [
        _Line(
          label: 'Highest place you slept',
          words: fitness.highestSleptM == 0 ? 'In the plains' : ref.altitude(fitness.highestSleptM),
          value: fitness.highestSleptM.toDouble(),
          max: 6000,
          steps: 60,
          help: 'Nights count. Passes you only crossed do not.',
          onChanged: (v) => onChanged(fitness.copyWith(highestSleptM: v.round())),
        ),
        _Line(
          label: 'Longest walk in a day',
          words: fitness.longestWalkKm == 0 ? 'Not yet' : '${fitness.longestWalkKm} km',
          value: fitness.longestWalkKm.toDouble(),
          max: 50,
          steps: 50,
          onChanged: (v) => onChanged(fitness.copyWith(longestWalkKm: v.round())),
        ),
        _Line(
          label: 'Active days a week',
          words: fitness.activeDays == 0 ? 'None' : '${fitness.activeDays}',
          value: fitness.activeDays.toDouble(),
          max: 7,
          steps: 7,
          help: 'Days with half an hour or more of exercise.',
          onChanged: (v) => onChanged(fitness.copyWith(activeDays: v.round())),
        ),
        _Line(
          label: 'A 5 km run',
          words: run == null ? 'Never timed' : '$run min',
          value: (run ?? 40).toDouble(),
          min: 16,
          max: 70,
          steps: 54,
          isBlank: run == null,
          onChanged: (v) => onChanged(fitness.copyWith(run5kMinutes: v.round())),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: PickChip(
            label: 'I never timed one',
            picked: run == null,
            onTap: () => onChanged(
              Fitness(
                activeDays: fitness.activeDays,
                highestSleptM: fitness.highestSleptM,
                longestWalkKm: fitness.longestWalkKm,
                run5kMinutes: run == null ? 40 : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.words,
    required this.value,
    required this.max,
    required this.steps,
    required this.onChanged,
    this.min = 0,
    this.help,
    this.isBlank = false,
  });

  final String label;

  /// The answer, as people say it.
  final String words;
  final double value, min, max;
  final int steps;
  final String? help;

  /// Nothing said yet, so the handle stays pale until it is touched.
  final bool isBlank;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            // Large text puts the answer under the question.
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 12,
                children: [
                  Text(label, style: Type.smallStrong.ink(context)),
                  Text(words, style: Type.figure(22).copyWith(color: isBlank ? c.inkFaint : c.ink)),
                ],
              ),
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              // The steps are felt and read, not counted.
              activeTickMarkColor: Colors.transparent,
              inactiveTickMarkColor: Colors.transparent,
              thumbColor: isBlank ? c.inkFaint : null,
              activeTrackColor: isBlank ? c.sunken : null,
              padding: const EdgeInsets.symmetric(horizontal: 13),
            ),
            child: SizedBox(
              height: 48,
              child: MergeSemantics(
                child: Semantics(
                  label: label,
                  child: Slider(
                    value: value.clamp(min, max),
                    min: min,
                    max: max,
                    divisions: steps,
                    semanticFormatterCallback: (_) => words,
                    onChanged: (v) {
                      if (v.round() == value.round()) return;
                      Haptics.tick();
                      onChanged(v);
                    },
                  ),
                ),
              ),
            ),
          ),
          if (help case final help?) Text(help, style: Type.small.soft(context)),
        ],
      ),
    );
  }
}
