import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/person.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/trail_reports.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access_panel.dart';

/// What people who were on the path in the last days say about it.
class TrailReportsSection extends ConsumerStatefulWidget {
  const TrailReportsSection({required this.trek, super.key});

  final Trek trek;

  @override
  ConsumerState<TrailReportsSection> createState() => _TrailReportsSectionState();
}

class _TrailReportsSectionState extends ConsumerState<TrailReportsSection> {
  bool _all = false;

  static const _few = 2;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final reports = ref.watch(trailReportsForProvider(trek.id));
    final shown = _all ? reports : reports.take(_few).toList();
    final mayReport = ref.watch(guardProvider).can(Permission.reportTrail);
    return Padding(
      padding: Space.pageOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            'From the trail',
            padding: const EdgeInsets.only(top: 38, bottom: 12),
            action: mayReport ? 'Add a report' : null,
            onAction: () => _add(context),
          ),
          if (reports.isEmpty)
            Text(
              mayReport
                  ? 'No reports yet. If you were there, tell the next group what the path is like.'
                  : 'No reports yet.',
              style: Type.body.soft(context),
            )
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, report) in shown.indexed) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
                    _Report(key: ValueKey(report.id), report: report, mayConfirm: mayReport),
                  ],
                ],
              ),
            ),
          if (shown.length < reports.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextAction(
                label: 'Show all ${reports.length} reports',
                onTap: () => setState(() => _all = true),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context) => showTrailSheet<void>(
    context,
    title: 'What is the path like?',
    builder: (_) => _NewReport(trek: widget.trek),
  );
}

class _Report extends ConsumerWidget {
  const _Report({required this.report, required this.mayConfirm, super.key});

  final TrailReport report;
  final bool mayConfirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(clockProvider)();
    final me = ref.watch(currentUserProvider)?.id;
    final author = ref.watch(userByIdProvider(report.authorId));
    final saw = report.confirmedBy.contains(me);
    final (tone, icon) = lookOf(report.condition);
    final count = report.confirmedBy.length;
    final mayAgree = mayConfirm && report.authorId != me;
    // Beside a name there is no room for a button in large letters.
    final below = hasLargeLetters(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Tag(report.condition.label, tone: tone, icon: icon),
              if (report.isSample) const Tag('Sample report'),
              if (report.verified)
                const Tag('Confirmed by a leader', tone: Tone.good, icon: Icons.verified_outlined),
            ],
          ),
          const SizedBox(height: 10),
          Text(report.text, style: Type.body.ink(context)),
          const SizedBox(height: 12),
          Row(
            children: [
              ExcludeSemantics(child: PersonAvatar(report.authorId, size: 34)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.authorId == me ? 'You' : author?.name ?? 'Someone who has left',
                      style: Type.smallStrong.ink(context),
                    ),
                    Text(
                      [
                        Format.ago(report.at, now),
                        if (count > 0) '${Format.plural(count, 'person', 'people')} saw the same',
                      ].join(', '),
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
              if (mayAgree && !below) ...[
                const SizedBox(width: 10),
                _StillTrue(report: report, saw: saw),
              ],
            ],
          ),
          if (mayAgree && below) ...[
            const SizedBox(height: 10),
            _StillTrue(report: report, saw: saw),
          ],
        ],
      ),
    );
  }
}

/// "I saw the same." Turns into a quiet tick once it has been said.
class _StillTrue extends ConsumerWidget {
  const _StillTrue({required this.report, required this.saw});

  final TrailReport report;
  final bool saw;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AnimatedSwitcher(
    duration: Motion.base,
    switchInCurve: Motion.ascend,
    transitionBuilder: plainFade,
    child: saw
        ? Padding(
            key: const ValueKey('said'),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_rounded, size: 19, color: context.palette.good),
                const SizedBox(width: 5),
                Text('You agree', style: Type.smallStrong.tint(context.palette.good)),
              ],
            ),
          )
        : QuietButton(
            key: const ValueKey('ask'),
            label: 'Still true',
            onPressed: () {
              final done = attemptDo(
                context,
                () => ref.read(trailReportsProvider.notifier).confirm(report.id),
              );
              if (done) Haptics.land();
            },
          ),
  );
}

/// How a condition looks: never by colour alone.
(Tone, IconData) lookOf(TrailCondition condition) => switch (condition) {
  TrailCondition.clear => (Tone.good, Icons.check_rounded),
  TrailCondition.snow => (Tone.info, Icons.ac_unit_rounded),
  TrailCondition.ice => (Tone.info, Icons.downhill_skiing_outlined),
  TrailCondition.mud => (Tone.warn, Icons.grass_rounded),
  TrailCondition.landslide => (Tone.danger, Icons.landslide_outlined),
  TrailCondition.highWater => (Tone.warn, Icons.water_rounded),
  TrailCondition.closed => (Tone.danger, Icons.block_rounded),
};

class _NewReport extends ConsumerStatefulWidget {
  const _NewReport({required this.trek});

  final Trek trek;

  @override
  ConsumerState<_NewReport> createState() => _NewReportState();
}

class _NewReportState extends ConsumerState<_NewReport> {
  final _text = TextEditingController();
  TrailCondition? _condition;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final condition in TrailCondition.values)
            PickChip(
              label: condition.label,
              icon: lookOf(condition).$2,
              picked: _condition == condition,
              onTap: () => setState(() {
                _condition = condition;
                _error = null;
              }),
            ),
        ],
      ),
      const SizedBox(height: 18),
      Entry(
        label: 'What you saw, and where',
        controller: _text,
        hint: 'Ice on the last bend before the camp',
        lines: 3,
        maxLength: 280,
      ),
      if (_error case final error?) ...[
        const SizedBox(height: 10),
        Text(error, style: Type.smallStrong.tint(context.palette.danger)),
      ],
      const SizedBox(height: 18),
      SunButton(label: 'Post the report', onPressed: _post),
      const SizedBox(height: 10),
      Text(
        'Shown to everyone looking at ${widget.trek.name}, with your name.',
        style: Type.small.soft(context),
        textAlign: TextAlign.center,
      ),
    ],
  );

  void _post() {
    final condition = _condition;
    if (condition == null) {
      setState(() => _error = 'Pick what fits best first.');
      return;
    }
    final refusal = refusalOf(
      () => ref
          .read(trailReportsProvider.notifier)
          .add(trekId: widget.trek.id, condition: condition, text: _text.text),
    );
    if (refusal != null) {
      setState(() => _error = refusal);
      return;
    }
    Haptics.land();
    Navigator.of(context).pop();
    showToast(context, 'Your report is up. Thank you.', icon: Icons.check_rounded);
  }
}
