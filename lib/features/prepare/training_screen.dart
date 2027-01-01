import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/prepare.dart';
import '../../domain/domain.dart';
import 'climb_plan.dart';
import 'hill_header.dart';
import 'hill_motion.dart';
import 'tick_mark.dart';
import 'training_words.dart';

/// Eight weeks of getting fit, as a climb: every session that is ticked is a
/// step up the hill.
class TrainingScreen extends ConsumerStatefulWidget {
  const TrainingScreen({super.key});

  @override
  ConsumerState<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends ConsumerState<TrainingScreen>
    with SingleTickerProviderStateMixin {
  late int _week = _plan().now.number;
  late final _hill = HillMotion(this, standing: _plan().standing, week: _week);
  bool _opened = false;

  ClimbPlan _plan() => ClimbPlan(
    ref.read(trainingProvider),
    daysToGo: ref.read(nextTripProvider)?.daysToGo(ref.read(todayProvider)),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hill.still = Motion.reduced(context);
    if (_opened) return;
    _opened = true;
    _hill.open(_week);
  }

  @override
  void dispose() {
    _hill.dispose();
    super.dispose();
  }

  void _open(int week) {
    _hill.look(week);
    if (week == _week) return;
    Haptics.tick();
    setState(() => _week = week);
  }

  void _tick(TrainingSession session) {
    if (!attemptDo(context, () => ref.read(trainingProvider.notifier).toggle(session.id))) return;
    _hill.climb(_plan().standing, week: _week);
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(nextTripProvider);
    final today = ref.watch(todayProvider);
    final plan = ClimbPlan(ref.watch(trainingProvider), daysToGo: trip?.daysToGo(today));
    final words = TrainingWords(plan, today: today, trek: trip?.trek.name);
    final week = ClimbPlan.weeks[_week - 1];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          HillHeader(
            scene: trip?.trek.scene ?? EmptyState.quiet,
            plan: plan,
            motion: _hill,
            week: _week,
            onWeek: _open,
          ),
          SliverPadding(
            padding: Space.page.copyWith(
              top: 14,
              bottom: 40 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList.list(
              children: Ascend.all([
                Row(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: Motion.base,
                        transitionBuilder: plainFade,
                        layoutBuilder: (now, before) =>
                            Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
                        child: _WeekTitle(
                          week,
                          key: ValueKey(_week),
                          note: _noteOn(plan, words, week),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _Turn(
                      icon: Icons.chevron_left_rounded,
                      label: 'The week before',
                      onPressed: _week > 1 ? () => _open(_week - 1) : null,
                    ),
                    const SizedBox(width: 8),
                    _Turn(
                      icon: Icons.chevron_right_rounded,
                      label: 'The week after',
                      onPressed: _week < ClimbPlan.weeks.length ? () => _open(_week + 1) : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Grow(
                  child: Column(
                    children: [
                      for (final session in week.sessions)
                        _SessionRow(
                          session,
                          key: ValueKey(session.id),
                          done: plan.isDone(session),
                          onToggle: () => _tick(session),
                        ),
                    ],
                  ),
                ),
                if (_week != plan.now.number && !plan.isComplete)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: QuietButton(
                        label: 'Back to week ${plan.now.number}',
                        onPressed: () => _open(plan.now.number),
                      ),
                    ),
                  ),
                SectionTitle(words.headline, padding: const EdgeInsets.only(top: 34, bottom: 8)),
                Text(words.advice, style: Type.body.ink(context)),
                if (words.shortfall case final text?) ...[
                  const SizedBox(height: 10),
                  Text(text, style: Type.body.ink(context)),
                ],
                if (trip != null) ...[
                  const SizedBox(height: 6),
                  TrailRow(
                    icon: Icons.landscape_outlined,
                    title: 'Am I ready for ${trip.trek.name}?',
                    detail: 'See what it asks for, next to what you have told us.',
                    onTap: () => context.push(Routes.trek(trip.trek.id)),
                  ),
                ],
                const SectionTitle('Test yourself', padding: EdgeInsets.only(top: 30, bottom: 10)),
                const _Test(),
                const SizedBox(height: 22),
                Text(Safety.trainingCaution, style: Type.small.soft(context)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// What to know about a week besides its name.
  String _noteOn(ClimbPlan plan, TrainingWords words, ClimbWeek week) {
    if (plan.isFinished(week)) return 'Done';
    final dates = words.datesOf(week);
    return switch (plan) {
      _ when !plan.fits(week) => 'No time for this one before you leave',
      _ when week == plan.now && plan.spareDays == 0 && dates != null => 'This week, $dates',
      _ when dates != null => dates,
      _ when week == plan.now => 'The one to do now',
      _ => 'About ${Format.duration(Duration(minutes: week.minutes))} in all',
    };
  }
}

/// To the next week or the one before, faint at either end of the plan.
class _Turn extends StatelessWidget {
  const _Turn({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: onPressed == null ? .35 : 1,
    duration: Motion.quick,
    child: RoundAction(icon: icon, label: label, onPressed: onPressed),
  );
}

class _WeekTitle extends StatelessWidget {
  const _WeekTitle(this.week, {required this.note, super.key});

  final ClimbWeek week;
  final String note;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Week ${week.number}', style: Type.smallStrong.soft(context)),
        Semantics(header: true, child: Text(week.focus, style: Type.title.ink(context))),
        const SizedBox(height: 2),
        Text(note, style: Type.small.soft(context)),
      ],
    ),
  );
}

/// One session to tick off.
class _SessionRow extends StatelessWidget {
  const _SessionRow(this.session, {required this.done, required this.onToggle, super.key});

  final TrainingSession session;
  final bool done;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MergeSemantics(
      child: Semantics(
        checked: done,
        child: Pressable(
          onTap: onToggle,
          depth: .012,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 30,
                  child: Icon(_icon, size: 23, color: done ? c.inkFaint : c.inkSoft),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: Motion.base,
                        style: Type.bodyStrong.copyWith(
                          color: done ? c.inkSoft : c.ink,
                          height: 1.25,
                        ),
                        child: Text(session.title),
                      ),
                      const SizedBox(height: 3),
                      Text(session.detail, style: Type.small.soft(context)),
                      const SizedBox(height: 5),
                      Text(
                        Format.duration(Duration(minutes: session.minutes)),
                        style: Type.caption.ink(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                TickMark(done),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData get _icon => switch (session.kind) {
    _ when session.title.toLowerCase().contains('stairs') => Icons.stairs_outlined,
    TrainingKind.cardio => Icons.directions_run_rounded,
    TrainingKind.strength => Icons.fitness_center_rounded,
    TrainingKind.hike => Icons.hiking_rounded,
    TrainingKind.mobility => Icons.self_improvement_rounded,
    TrainingKind.rest => Icons.hotel_outlined,
  };
}

/// The one number that says whether it worked.
class _Test extends StatelessWidget {
  const _Test();

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ExcludeSemantics(
          child: Wrap(
            spacing: 34,
            runSpacing: 12,
            children: [
              Figure(value: '5', unit: 'km', label: 'without stopping', size: 40),
              Figure(
                value: '${Safety.trainingTargetMinutes}',
                unit: 'min',
                label: 'or less',
                size: 40,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '${Safety.trainingTarget} ${Safety.trainingSteppingStone}',
          style: Type.body.ink(context),
        ),
      ],
    ),
  );
}
