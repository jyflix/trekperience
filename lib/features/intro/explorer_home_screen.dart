import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/announcement_banner.dart';
import '../../common/help_button.dart';
import '../../common/paused_note.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/stone_road.dart';
import '../../data/store/approvals.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../data/store/users.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/domain.dart';
import 'explorer_sections.dart';
import 'ready_steps.dart';

/// Home for someone new. One big thing: the road to trail-ready. Below it, in
/// a quieter voice, what there is to do until then.
///
/// The party in the scene has come as far up the path as the steps that are
/// done.
class ExplorerHomeScreen extends ConsumerWidget {
  const ExplorerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final done = me == null ? const <ReadyStep>{} : ReadyStep.allDoneBy(me);
    final news = ref.watch(activeAnnouncementsProvider);
    final alerts = news.where((a) => a.level == AdvisoryLevel.alert).toList();
    final waiting = [
      for (final approval in ref.watch(myApprovalsProvider))
        if (approval.isPending) approval,
    ];
    final slivers = [
      for (final part in Ascend.all([
        if (me?.suspended ?? false) const _Inset(child: PausedNote()),
        // What could hurt someone comes before everything else.
        for (final alert in alerts) _Inset(child: _Notice(alert)),
        _Inset(
          child: _RoadToReady(me: me, done: done),
        ),
        for (final approval in waiting) _Inset(child: ApplicationWaiting(approval)),
        for (final a in news)
          if (!alerts.contains(a)) _Inset(child: _Notice(a)),
        const _Inset(child: QuizInvitation()),
        const FirstTreksRail(),
        const _Inset(child: NextLesson()),
      ]))
        SliverToBoxAdapter(child: part),
    ];
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: .08, end: .08 + .84 * done.length / ReadyStep.values.length),
      duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 2600),
      curve: Curves.easeInOutCubic,
      builder: (context, at, _) => TabPage(
        header: _header(context, ref, me: me, done: done, at: at),
        slivers: slivers,
      ),
    );
  }

  Widget _header(
    BuildContext context,
    WidgetRef ref, {
    required AppUser? me,
    required Set<ReadyStep> done,
    required double at,
  }) {
    final now = ref.watch(clockProvider)();
    final next = me == null ? null : ReadyStep.nextFor(me);
    return SceneHeader(
      scene: Role.explorer.scene,
      hour: now.hour + now.minute / 60,
      moonPhase: moonPhaseAt(now),
      height: 300,
      trekker: at,
      kicker: Text('${greetingAt(now)}, ${me?.firstName ?? 'there'}'),
      title: stepsToGo(done.length),
      detail: next == null ? null : 'Next: ${next.title.toLowerCase()}',
      actions: [
        const HelpButton(),
        RoundAction(
          icon: Icons.notifications_none_rounded,
          label: 'Notifications',
          badge: ref.watch(unreadCountProvider),
          onScene: true,
          onPressed: () => context.push(Routes.notifications),
        ),
      ],
    );
  }
}

/// How someone is greeted at this time of day.
String greetingAt(DateTime now) => switch (now.hour) {
  >= 4 && < 12 => 'Good morning',
  >= 12 && < 17 => 'Good afternoon',
  >= 17 && < 22 => 'Good evening',
  // Anyone awake now is either starting for a summit or cannot sleep.
  _ => 'You are up late',
};

class _RoadToReady extends StatelessWidget {
  const _RoadToReady({required this.me, required this.done});

  final AppUser? me;
  final Set<ReadyStep> done;

  @override
  Widget build(BuildContext context) {
    final me = this.me;
    final next = me == null ? ReadyStep.about : ReadyStep.nextFor(me);
    void open(ReadyStep? step) =>
        context.push(step == null ? Routes.trailReady : Routes.trailReadyAt(step.name));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Your road to trail-ready',
          padding: const EdgeInsets.only(top: 14, bottom: 4),
        ),
        Text(
          done.length == ReadyStep.values.length
              ? 'Everything a leader needs to know is there.'
              : '${done.isEmpty ? '' : '${done.length} of ${ReadyStep.values.length} done. '}'
                    'Booking opens when a leader knows who you are.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 4),
        StoneRoad(
          stone: 54,
          stops: [
            for (final step in ReadyStep.values)
              RoadStop(
                step.short,
                done: done.contains(step),
                icon: step.icon,
                onTap: () => open(step),
              ),
          ],
        ),
        const SizedBox(height: 20),
        SunButton(
          label: me == null || next == null ? 'Become a member' : readyAction(next, me),
          onPressed: () => open(next),
        ),
      ],
    );
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: Space.pageOf(context), child: child);
}

class _Notice extends StatelessWidget {
  const _Notice(this.announcement);

  final Announcement announcement;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: AnnouncementCard(announcement, key: ValueKey(announcement.id)),
  );
}
