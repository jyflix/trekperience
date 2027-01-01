import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../common/access_note.dart';
import '../../common/stone_rail.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/catalog/lessons_data.dart';
import '../../data/store/clock.dart';
import '../../data/store/prepare.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'balanced.dart';
import 'large_text.dart';
import 'match_land.dart';
import 'match_rules.dart';

/// Someone has asked to lead or to organise and nobody has answered yet.
class ApplicationWaiting extends ConsumerWidget {
  const ApplicationWaiting(this.approval, {super.key});

  final Approval approval;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final what = switch (approval.kind) {
      ApprovalKind.leaderRole => 'to become a trek leader',
      ApprovalKind.organiserRole => 'to become an organiser',
      ApprovalKind.trekListing => 'to list a trek',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: TrailRow(
        icon: Icons.hourglass_top_rounded,
        title: 'You asked $what',
        detail:
            'Sent ${Format.ago(approval.submittedAt, now)}. An admin is reading it, and the '
            'answer comes as a notification.',
        onTap: () => context.push(Routes.apply),
      ),
    );
  }
}

/// The way into the quiz: three countries it could send you to.
class QuizInvitation extends ConsumerWidget {
  const QuizInvitation({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider.select((day) => day.month));
    final c = context.palette;
    final lands = [
      for (final wish in const [Wish.sea, Wish.snow, Wish.forts])
        landFor(month: month, wishes: {wish}),
    ];
    final windows = ExcludeSemantics(
      child: SizedBox(
        width: 132,
        height: 96,
        child: Stack(
          children: [
            for (final (i, left) in const [(0, 0.0), (2, 70.0), (1, 28.0)])
              Positioned(
                left: left,
                bottom: 0,
                child: Container(
                  width: i == 1 ? 76 : 62,
                  height: i == 1 ? 96 : 76,
                  padding: const EdgeInsets.all(3),
                  // A rim of the panel's own colour sets each window apart.
                  decoration: ShapeDecoration(color: c.surface, shape: const StoneBorder(foot: 11)),
                  child: ClipPath(
                    clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 9)),
                    child: Diorama(scene: lands[i], hour: 9.5, alive: false),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Balanced(child: Text('Which trek should I do?', style: Type.heading.ink(context))),
        const SizedBox(height: 4),
        Text('Six quick questions, three treks, and why.', style: Type.small.soft(context)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Panel(
        onTap: () => context.push(Routes.match),
        label: 'Which trek should I do? Six quick questions, three treks, and why',
        child: largeText(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [windows, const SizedBox(height: 14), words],
              )
            : Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: 14),
                  windows,
                ],
              ),
      ),
    );
  }
}

/// Beginner-friendly treks that are in season in [month] and have nothing
/// standing in their way: not closed, not restricted, no avalanche alert.
List<Trek> firstTreks(List<Trek> treks, int month) => [
  for (final trek in treks)
    if (trek.beginnerFriendly &&
        trek.isInSeason(month) &&
        trek.access != Access.closed &&
        trek.access != Access.restricted &&
        !avalancheAlert(trek, month))
      trek,
]..sort((a, b) => a.difficulty.index.compareTo(b.difficulty.index));

/// Good first treks this month.
class FirstTreksRail extends ConsumerWidget {
  const FirstTreksRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider.select((day) => day.month));
    final treks = firstTreks(ref.watch(liveTreksProvider), month);
    if (treks.isEmpty) return const SizedBox.shrink();
    final checked = checkedDay(treks.first);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: Space.pageOf(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                'First treks for ${Format.month(month)}',
                action: 'See all',
                onAction: () => context.go(Routes.explore),
                padding: const EdgeInsets.only(top: 34, bottom: 4),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Balanced(
                  child: Text(
                    'Marked for beginners, with a guide.'
                    '${checked.isEmpty ? '' : ' Access checked on $checked.'}',
                    style: Type.small.soft(context),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
        StoneRail(
          treks: treks.take(8).toList(),
          width: 190,
          noteFor: (trek) => trek.access == Access.permitOnly
              ? (text: trek.access.label, tone: accessLook(trek).tone)
              : null,
        ),
      ],
    );
  }
}

/// The first lesson that has not been finished.
class NextLesson extends ConsumerWidget {
  const NextLesson({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = ref.watch(learnProvider);
    final next = lessons.where((lesson) => !finished.containsKey(lesson.id)).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Learn before you go',
          action: 'All lessons',
          onAction: () => context.go(Routes.learn),
          padding: const EdgeInsets.only(top: 34, bottom: 4),
        ),
        if (next == null)
          Text(
            'You have finished all ${lessons.length} lessons. Taking one again never hurts.',
            style: Type.body.soft(context),
          )
        else
          TrailRow(
            leading: RoadStone(
              cap: Role.explorer.cap,
              width: 44,
              unpainted: true,
              seed: 9,
              child: Text(
                '${lessons.indexOf(next) + 1}',
                textScaler: TextScaler.noScaling,
                style: Type.figure(24).ink(context),
              ),
            ),
            title: next.title,
            detail: '${Format.plural(next.minutes, 'minute')}, then a short quiz',
            onTap: () => context.push(Routes.lesson(next.id)),
          ),
      ],
    );
  }
}
