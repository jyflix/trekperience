import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/who_sees_health.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'go_down.dart';
import 'oximeter_sheet.dart';
import 'sos_words.dart';
import 'symptom_check.dart';
import 'trail_plan.dart';

/// What the answers add up to: in words, then what to do, and only then the
/// numbers.
class CheckResult extends ConsumerWidget {
  const CheckResult({required this.onAgain, super.key});

  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checks = ref.watch(symptomChecksProvider);
    if (checks.isEmpty) return const SizedBox.shrink();
    final check = checks.first;
    final score = check.score;
    final now = ref.watch(clockProvider)();
    final trek = ref.watch(trailOfferProvider)?.trek;
    final before = checks
        .skip(1)
        .where((old) => now.difference(old.at) < const Duration(hours: 36))
        .firstOrNull;
    // However early it is, this much is not explained away.
    final isUrgent = score.severity == AmsSeverity.severe || score.hasSevereSymptom;
    final sentences = [
      for (final sentence in score.advice.split(RegExp(r'(?<=\.) ')))
        // It is the headline already.
        if (sentence != '${headlineOf(score)}.') sentence,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: Ascend.all([
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            check.isEarly && score.isUnwell && !isUrgent
                ? 'Too early to be sure'
                : headlineOf(score),
            style: Type.display.ink(context),
          ),
        ),
        if (check.isEarly)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(Safety.waitBeforeScoring, style: Type.bodyStrong.ink(context)),
          ),
        if (before != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_compared(check, before, now), style: Type.bodyStrong.ink(context)),
          ),
        const SizedBox(height: 14),
        for (final sentence in sentences)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(
              sentence,
              style: Type.heading.copyWith(
                height: 1.38,
                color: context.palette.ink,
                fontVariations: Type.body.fontVariations,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Panel(
          color: context.palette.dangerWash,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.south_rounded, size: 26, color: context.palette.danger),
                  const SizedBox(width: 12),
                  Expanded(child: Text(LakeLouise.redFlags, style: Type.bodyStrong.ink(context))),
                ],
              ),
              const SizedBox(height: 12),
              // These three are the easiest to say, and not all there is.
              QuietButton(
                label: 'All the danger signs',
                icon: Icons.list_rounded,
                onPressed: () => _showSigns(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (score.isUnwell) _Told(score),
        _Numbers(check),
        const _LeaderRow(),
        if (!score.isUnwell) _HeightRules(trek),
        if (checks.length > 1) _Earlier(checks.skip(1).take(5).toList(), now),
        const SizedBox(height: 22),
        Align(
          alignment: Alignment.centerLeft,
          child: QuietButton(label: 'Check again', icon: Icons.refresh_rounded, onPressed: onAgain),
        ),
        const SizedBox(height: 16),
        Text('${Safety.symptomCheckIsNot} $whereHealthIsKept', style: Type.small.soft(context)),
      ]),
    );
  }

  static String _compared(SymptomCheck now, SymptomCheck before, DateTime today) {
    final at = _when(before.at, today);
    final (a, b) = (before.score.total, now.score.total);
    return b > a
        ? 'Worse than $at: $a then, $b now.'
        : b < a
        ? 'Better than $at: $a then, $b now.'
        : 'The same as $at: $b.';
  }
}

Future<void> _showSigns(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'Any one of these: go down now',
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (:where, :flag) in dangerSigns) ...[
        Semantics(header: true, child: Text(where, style: Type.heading.ink(context))),
        const SizedBox(height: 6),
        for (final sign in flag.signs)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(sign, style: Type.body.ink(context)),
          ),
        const SizedBox(height: 14),
      ],
      Text(Safety.redFlagRule, style: Type.bodyStrong.ink(context)),
    ],
  ),
);

/// "at 4:10 pm", "yesterday at 4:10 pm", "on Fri, 8 Jan".
String _when(DateTime at, DateTime now) => switch (at.daysUntil(now)) {
  0 => 'at ${Format.time(at)}',
  1 => 'yesterday at ${Format.time(at)}',
  _ => 'on ${Format.day(at)}',
};

/// Under the result: tell the leader, when there is one and a reason to.
class ResultButton extends ConsumerWidget {
  const ResultButton({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final check = ref.watch(symptomChecksProvider.select((checks) => checks.firstOrNull));
    final leader = ref.watch(myLeaderProvider);
    if (check == null || leader == null || !check.score.isUnwell) {
      return SunButton(label: 'Done', onPressed: onDone);
    }
    final note = noteOf(check.score);
    if (ref.watch(toldProvider(note)) != null) {
      return SunButton(label: 'Done', onPressed: onDone);
    }
    return SunButton(
      label: 'Tell ${leader.firstName}',
      icon: Icons.campaign_rounded,
      onPressed: () => tellLeader(
        context,
        ref,
        severity: check.score.severity.index >= AmsSeverity.moderate.index
            ? Severity.high
            : Severity.medium,
        note: note,
      ),
    );
  }
}

/// Shows that the leader has it, once they do. The button for it is in the dock.
class _Told extends ConsumerWidget {
  const _Told(this.score);

  final LakeLouise score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = noteOf(score);
    return ref.watch(toldProvider(note)) == null
        ? const SizedBox.shrink()
        : TellLeader(severity: Severity.medium, note: note);
  }
}

/// The score, answer by answer, and the oximeter's two numbers.
class _Numbers extends ConsumerWidget {
  const _Numbers(this.check);

  final SymptomCheck check;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('${check.score.total} of 12'),
        for (final question in Question.values)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: Text(question.name, style: Type.body.soft(context))),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Text(
                      question.answers[question.of(check.score)],
                      style: Type.bodyStrong.ink(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Divider(height: 18, color: c.line),
        TrailRow(
          icon: Icons.bloodtype_outlined,
          title: check.spo2 == null
              ? 'Add an oximeter reading'
              : 'Oxygen ${check.spo2}%, pulse ${check.pulse}',
          detail: check.spo2 == null
              ? 'If someone in the group carries one. It does not change the score.'
              : Safety.oximeterLimits,
          onTap: () => askReading(context, ref),
        ),
        const SizedBox(height: 4),
        Text(
          'Checked at ${Format.time(check.at)}${placeOf(ref, check)}',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}

/// A leader checks a dozen people, and that round has a page of its own.
class _LeaderRow extends ConsumerWidget {
  const _LeaderRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(onTrailBatchProvider);
    if (batch == null) return const SizedBox.shrink();
    return TrailRow(
      icon: Icons.groups_rounded,
      title: 'Your health round',
      detail: 'Checks on your trekkers are written down there, with their names.',
      onTap: () => context.push(Routes.health(batch.id)),
    );
  }
}

/// For those who are well: how to stay that way.
class _HeightRules extends StatelessWidget {
  const _HeightRules(this.trek);

  final Trek? trek;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionTitle('Before you sleep higher'),
      if (trek?.region == TrekRegion.ladakh) ...[
        Text(Safety.ladakhArrival, style: Type.bodyStrong.ink(context)),
        const SizedBox(height: 12),
      ],
      for (final (:title, :text) in Safety.acclimatise) ...[
        Text(title, style: Type.heading.ink(context)),
        Text(text, style: Type.body.soft(context)),
        const SizedBox(height: 12),
      ],
    ],
  );
}

class _Earlier extends ConsumerWidget {
  const _Earlier(this.checks, this.now);

  final List<SymptomCheck> checks;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        'Before this',
        action: 'Forget them',
        onAction: () => ref.read(symptomChecksProvider.notifier).keepLast(),
      ),
      for (final check in checks)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${Format.day(check.at)}, ${Format.time(check.at)}${placeOf(ref, check)}',
                  style: Type.body.soft(context),
                ),
              ),
              const SizedBox(width: 12),
              Text('${check.score.total} of 12', style: Type.bodyStrong.ink(context)),
            ],
          ),
        ),
    ],
  );
}
