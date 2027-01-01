import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../core/theme/palette.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'plans.dart';
import 'voice.dart';

/// The two things to do here besides reading: say something, and find company.
/// Whoever cannot say anything yet is told why, and what to do about it.
class CampfireDoors extends ConsumerWidget {
  const CampfireDoors({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = upcomingPlans(ref.watch(feedProvider), ref.watch(clockProvider)());
    final free = plans.where((post) => post.buddy!.seatsLeft > 0).length;
    return RowGroup(
      children: [
        const _Say(),
        TrailRow(
          leading: const _Badge(Icons.airport_shuttle_rounded),
          title: 'Who is going my way?',
          detail: switch (free) {
            0 when plans.isEmpty => 'No plans to travel together right now',
            0 => 'Every seat is taken for now',
            _ => '${Format.plural(free, 'plan')} with a free seat',
          },
          onTap: () => context.push(Routes.buddies),
        ),
      ],
    );
  }
}

class _Say extends ConsumerWidget {
  const _Say();

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(voiceProvider)) {
    Voice.open => TrailRow(
      leading: PersonAvatar(ref.watch(currentUserProvider)?.id ?? '', size: 42),
      title: 'What was the trail like?',
      detail: 'Tell the next group, or ask them',
      onTap: () => context.push(Routes.compose),
    ),
    Voice.closed => const TrailRow(
      leading: _Badge(Icons.nights_stay_rounded),
      title: 'The campfire is closed for now',
      detail: 'You can read everything here. New posts, comments and plans have to wait.',
    ),
    Voice.paused => const TrailRow(
      leading: _Badge(Icons.pause_rounded),
      title: 'Your account is paused',
      detail: 'You can read everything here, but not write.',
    ),
    Voice.notReady => TrailRow(
      leading: const _Badge(Icons.hiking_rounded),
      title: 'Want to write here too?',
      detail: stepsLine(ref.watch(stepsDoneProvider)),
      onTap: () => context.push(Routes.trailReady),
    ),
  };
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(color: context.palette.sunken, shape: BoxShape.circle),
    child: Icon(icon, size: 21, color: context.palette.ink),
  );
}

/// What a filter with nothing in it says.
class NothingHere extends ConsumerWidget {
  const NothingHere(this.kind, {super.key});

  /// Null when there is nothing at all.
  final PostKind? kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final may = ref.watch(voiceProvider) == Voice.open;
    final (title, message, action) = switch (kind) {
      null => ('Nobody has sat down yet', 'The first story gets the fire going.', 'Tell a story'),
      PostKind.story => (
        'No stories right now',
        'What surprised you on your last walk? That is usually the best one to tell.',
        'Tell a story',
      ),
      PostKind.question => (
        'No questions right now',
        'Ask about boots, buses or bad weather. Someone here has been there.',
        'Ask something',
      ),
      PostKind.buddy => (
        'No buddy plans right now',
        'If you are leaving soon, say from where and when. Others can take a seat.',
        'Start a plan',
      ),
    };
    return EmptyState(
      title: title,
      message: message,
      scene: EmptyState.quiet.copyWith(hour: 20.6),
      action: may ? action : null,
      onAction: () => context.push(composeFor(kind ?? PostKind.story)),
    );
  }
}

/// The composer, already set to [kind].
String composeFor(PostKind kind) => '${Routes.compose}?kind=${kind.name}';
