import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'briefing_plan.dart';
import 'group_hill.dart';
import 'incident_hill.dart';
import 'leader_batches.dart';
import 'trail_day.dart';

/// The day on its hill, in the light of [hour].
class BriefingHeader extends ConsumerWidget {
  const BriefingHeader(
    this.plan, {
    required this.batchId,
    required this.hour,
    required this.now,
    super.key,
  });

  final BriefingPlan plan;
  final String batchId;
  final double hour;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = MediaQuery.sizeOf(context), day = plan.day;
    final height = math.min(330.0, screen.height * .42);
    final group = ref.watch(groupProvider(batchId));
    return SceneHeader(
      scene: day.trek.scene,
      hour: hour,
      height: height + (Navigator.of(context).canPop() ? 46 : 0),
      kicker: Text('Day ${day.number}, ${Format.day(plan.date)}'),
      title: switch (now.daysUntil(plan.date)) {
        0 => 'Today',
        1 => 'Tomorrow',
        _ => 'The first day',
      },
      detail: day.plan.title,
      foot: HillFoot(
        height: height * .5,
        // The names under the hill have a fixed height. The page below says the
        // same at any size.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.05,
          child: GroupHill(
            day: day,
            km: 0,
            mark: day.goal,
            times: DayTimes(day, start: plan.start),
            hour: hour,
            walkers: [for (final entry in group) (name: entry.participant.name, flagged: false)],
            label: plan.outcome,
          ),
        ),
      ),
    );
  }
}

/// What the times on the wheel lead to, and what to look out for.
class BriefingOutcome extends StatelessWidget {
  const BriefingOutcome(this.plan, {required this.aboutTurn, super.key});

  final BriefingPlan plan;

  /// Whether the wheel is set to when they turn round, not to the start.
  final bool aboutTurn;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Grow(
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(plan.outcome, style: Type.body.ink(context)),
            const SizedBox(height: 4),
            Text(
              aboutTurn
                  ? 'Wherever you are by then, you go back. Suggested: an hour after you should be '
                        'there, and early enough for an hour of light at the end.'
                  : 'Estimated from the itinerary, halts included.',
              style: Type.small.soft(context),
            ),
            for (final caution in plan.cautions)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      caution.isGrave ? Icons.warning_amber_rounded : Icons.flashlight_on_rounded,
                      size: 21,
                      color: caution.isGrave ? c.danger : c.warn,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        caution.text,
                        style: Type.body.copyWith(color: caution.isGrave ? c.danger : c.warn),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
