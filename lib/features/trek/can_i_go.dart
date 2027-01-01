import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/longest_walk.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/users.dart';
import '../../domain/models/readiness.dart';
import '../../domain/models/trek.dart';
import '../../domain/role.dart';
import 'access_panel.dart';
import 'cramped.dart';

/// Whether the trail is open, whether the month is right, and whether this
/// person is ready for it. Comes before anything that could be bought.
class CanIGo extends ConsumerWidget {
  const CanIGo({required this.trek, required this.month, super.key});

  final Trek trek;

  /// The current month, 1 to 12.
  final int month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    return Padding(
      padding: Space.pageOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Can I go?', padding: EdgeInsets.only(top: 34, bottom: 12)),
          AccessPanel(trek: trek, month: month),
          const SizedBox(height: 26),
          _Season(trek: trek, month: month),
          if (me != null && me.role == Role.member) ...[
            const SizedBox(height: 26),
            _Readiness(
              score: ReadinessScore.forTrek(me, trek),
              isGuess: me.fitness.longestWalkKm == 0,
            ),
          ],
        ],
      ),
    );
  }
}

/// The year on this trail, with this month marked.
class _Season extends StatelessWidget {
  const _Season({required this.trek, required this.month});

  final Trek trek;
  final int month;

  @override
  Widget build(BuildContext context) {
    final best = trek.bestMonths, avoid = trek.avoidMonths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(seasonNow(trek, month), style: Type.heading.ink(context)),
        const SizedBox(height: 4),
        Text(
          [
            'Best in ${Format.monthList(best)}.',
            if (avoid.isNotEmpty) 'Closed or unsafe in ${Format.monthList(avoid)}.',
          ].join(' '),
          style: Type.small.soft(context),
        ),
        const SizedBox(height: 14),
        ExcludeSemantics(
          child: Reveal(
            builder: (context, t) =>
                SeasonStrip(best: best, avoid: avoid, now: month, height: 34, t: t),
          ),
        ),
      ],
    );
  }
}

/// This month on this trail, in a sentence.
String seasonNow(Trek trek, int month) {
  final name = Format.month(month);
  // A good month means nothing on a closed trail.
  if (trek.isClosed) return 'When it is open';
  if (trek.avoidMonths.contains(month)) return 'Closed or unsafe in $name';
  return trek.isInSeason(month) ? '$name is in season' : '$name is out of season';
}

/// How far a member's legs and lungs are from this trek, and what to work on.
class _Readiness extends StatelessWidget {
  const _Readiness({required this.score, required this.isGuess});

  final ReadinessScore score;

  /// They never said how far they have walked. That comes before any training.
  final bool isGuess;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final weakest = score.parts.reduce((a, b) => b.score < a.score ? b : a);
    return Panel(
      onTap: () => isGuess ? askLongestWalk(context) : context.push(Routes.training),
      child: GlyphAndWords(
        glyph: RingGauge(
          value: score.score / 100,
          size: 84,
          color: score.isReady ? c.good : c.sun,
          semanticsLabel: 'Your readiness is ${score.score} out of 100',
          // Large text may not push the number through the ring.
          child: SizedBox(
            width: 52,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RollingNumber(score.score, style: Type.figure(28).ink(context)),
            ),
          ),
        ),
        words: [
          Text(_verdict, style: Type.heading.ink(context)),
          const SizedBox(height: 4),
          HeightText(
            score.isReady ? weakest.hint : '${weakest.label} first. ${weakest.hint}',
            style: Type.small.soft(context),
          ),
        ],
      ),
    );
  }

  String get _verdict => switch (score.weeksToReady) {
    0 => 'Your training is there',
    final weeks => '${score.label}: about ${Format.plural(weeks, 'week')}',
  };
}
