import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../common/trek_stone.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/long_weekends.dart';
import '../../data/store/posts.dart';
import '../../data/store/trail_reports.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'day_stones.dart';
import 'season_ring.dart';
import 'trek_status.dart';

/// Treks that can be walked and are at their best this month, those with a
/// date on sale first.
final inSeasonNowProvider = Provider<List<Trek>>((ref) {
  final month = ref.watch(todayProvider.select((day) => day.month));
  DateTime? next(Trek trek) => ref.watch(openDatesProvider(trek.id)).firstOrNull?.batch.start;
  return [
    for (final trek in ref.watch(liveTreksProvider))
      if (trek.isInSeason(month) && shutNote(trek) == null) trek,
  ]..sort((a, b) {
    final x = next(a), y = next(b);
    if (x == null || y == null) return (x == null ? 1 : 0) - (y == null ? 1 : 0);
    return x.compareTo(y);
  });
});

/// What can be walked this month.
class InSeasonRail extends ConsumerWidget {
  const InSeasonRail({this.except, super.key});

  /// The trek the page is already about.
  final String? except;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider.select((day) => day.month));
    final treks = [
      for (final trek in ref.watch(inSeasonNowProvider))
        if (trek.id != except) trek,
    ];
    if (treks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: Space.pageOf(context),
          child: SectionTitle(
            'At their best in ${Format.month(month)}',
            action: 'See all',
            onAction: () => context.go(Routes.explore),
          ),
        ),
        StoneRail(
          treks: treks.take(8).toList(),
          width: 190,
          noteFor: (trek) => ref.noteOf(trek, month),
        ),
      ],
    );
  }
}

/// What people who are out there say. [about] comes first.
class FreshReports extends ConsumerWidget {
  const FreshReports({this.about, this.only = false, super.key});

  final String? about;

  /// Leaves out every other trek.
  final bool only;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(trailReportsProvider);
    final mine = all.where((report) => report.trekId == about);
    final shown = [
      ...mine.take(only ? 3 : 1),
      if (!only) ...all.where((report) => report.trekId != about),
    ].take(3);
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Fresh from the trail'),
        for (final (i, report) in shown.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
          _ReportRow(report),
        ],
      ],
    );
  }
}

class _ReportRow extends ConsumerWidget {
  const _ReportRow(this.report);

  final TrailReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final trek = ref.watch(trekByIdProvider(report.trekId));
    if (trek == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final (icon, tone) = conditionLook(report.condition);
    final (wash, ink) = tone.of(c);
    final who = switch (report) {
      TrailReport(isSample: true) => 'sample report',
      TrailReport(verified: true) => 'checked by a leader',
      _ => 'not yet checked by a leader',
    };
    return Pressable(
      onTap: () => context.push(Routes.trek(trek.id)),
      depth: .012,
      label:
          '${trek.name}: ${report.condition.label}. ${report.text} '
          '${Format.ago(report.at, now)}, $who',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: 42,
              child: DecoratedBox(
                decoration: BoxDecoration(color: wash, shape: BoxShape.circle),
                child: Icon(icon, size: 22, color: ink),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: report.condition.label,
                      children: [
                        TextSpan(
                          text: ' on ${trek.name}',
                          style: Type.heading.vary(weight: 480).ink(context),
                        ),
                      ],
                    ),
                    style: Type.heading.ink(context),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    report.text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Type.small.ink(context),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (report.verified) ...[
                        Icon(Icons.verified_rounded, size: 15, color: c.good),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          '${Format.ago(report.at, now)}, $who',
                          style: Type.caption.soft(context),
                        ),
                      ),
                    ],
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

/// A sign for the state of a path. Its word is always beside it.
(IconData, Tone) conditionLook(TrailCondition condition) => switch (condition) {
  TrailCondition.clear => (Icons.check_rounded, Tone.good),
  TrailCondition.snow => (Icons.ac_unit_rounded, Tone.info),
  TrailCondition.ice => (Icons.severe_cold_rounded, Tone.info),
  TrailCondition.mud => (Icons.water_drop_outlined, Tone.warn),
  TrailCondition.landslide => (Icons.landslide_outlined, Tone.danger),
  TrailCondition.highWater => (Icons.waves_rounded, Tone.warn),
  TrailCondition.closed => (Icons.block_rounded, Tone.danger),
};

/// The story to tell tonight: the best loved one, about [trekId] if there is
/// one. Never your own, and nothing nobody has vouched for.
Post? storyFor(List<Post> feed, {required String? me, String? trekId}) {
  final stories =
      [
        for (final post in feed)
          if (post.kind == PostKind.story && post.authorId != me && post.shabashCount > 0) post,
      ]..sort((a, b) {
        final own = (b.trekId == trekId ? 1 : 0) - (a.trekId == trekId ? 1 : 0);
        return trekId != null && own != 0 ? own : b.shabashCount.compareTo(a.shabashCount);
      });
  return stories.firstOrNull;
}

/// One story from the campfire, told over its own place.
class CampfireStory extends ConsumerWidget {
  const CampfireStory({this.about, super.key});

  final String? about;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = storyFor(
      ref.watch(feedProvider),
      me: ref.watch(currentUserProvider)?.id,
      trekId: about,
    );
    if (post == null) return const SizedBox.shrink();
    final c = context.palette;
    final author = ref.watch(userByIdProvider(post.authorId));
    final trek = post.trekId == null ? null : ref.watch(trekByIdProvider(post.trekId!));
    final scene = post.scene ?? trek?.scene;
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: Pressable(
        onTap: () => context.push(Routes.post(post.id)),
        depth: .01,
        label: 'From the campfire, by ${author?.name ?? 'someone who left'}: ${post.text}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (scene != null)
              SizedBox(
                height: 208,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: TiltBuilder(
                        builder: (_, tilt) => Diorama(scene: scene, shift: tilt),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -1,
                      height: RidgeEdge.height,
                      child: Transform.flip(
                        flipY: true,
                        child: RidgeEdge(color: c.ground, open: .5, seed: scene.seed + 3),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -1,
                      height: RidgeEdge.height,
                      child: RidgeEdge(color: c.ground, seed: scene.seed),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: Space.pageOf(context).copyWith(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Type.title
                        .vary(weight: 480, width: 100)
                        .ink(context)
                        .copyWith(height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      PersonAvatar(post.authorId, size: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SnugText(
                          [
                            author?.name ?? 'Someone who left',
                            if (trek != null) 'on ${trek.name}',
                          ].join(' '),
                          lines: null,
                          style: Type.smallStrong.ink(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SnugText(
                          '${Format.count(post.shabashCount)} shabash',
                          lines: null,
                          align: TextAlign.end,
                          style: Type.small.soft(context),
                        ),
                      ),
                    ],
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

/// The next days off that join up, and the way to the rest of them.
class WeekendRow extends ConsumerWidget {
  const WeekendRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(longWeekendsProvider(1)).firstOrNull;
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: TrailRow(
        leading: SizedBox(
          width: 54,
          child: Center(
            child: RoadStone(
              cap: DayPaint.holiday,
              width: 36,
              planted: false,
              child: Text(
                '${next.from.day}',
                style: Type.figure(20).copyWith(color: StonePaint.ink),
              ),
            ),
          ),
        ),
        title: 'Next long weekend',
        detail:
            '${next.name}, ${Format.range(next.from, next.to)}. ${Format.days(next.length)} off '
            '${next.leave.isEmpty ? 'without leave' : 'for ${Format.plural(next.leave.length, 'day')} of leave'}',
        onTap: () => context.push(Routes.longWeekends),
      ),
    );
  }
}

/// The way to the season dial.
class DialRow extends ConsumerWidget {
  const DialRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider.select((day) => day.month));
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: TrailRow(
        leading: SeasonMark(month: month),
        title: 'Season dial',
        detail:
            '${Ritu.of(month).label} now, ${Ritu.of(month).english.toLowerCase()}. '
            'Turn the year to see what each month is good for',
        onTap: () => context.push(Routes.season),
      ),
    );
  }
}
