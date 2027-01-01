import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../data/store/guard.dart';
import '../../domain/domain.dart';

/// Over a post that was taken down, for the two kinds of people who can still
/// open it.
class HiddenNote extends ConsumerWidget {
  const HiddenNote(this.post, {super.key});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final guard = ref.watch(guardProvider);
    final mine = guard.user?.id == post.authorId;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 18),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.warnWash, borderRadius: Corners.controlAll),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          child: TrailRow(
            icon: Icons.visibility_off_outlined,
            title: 'This post was taken down',
            detail: mine
                ? 'Only you and the moderators can still see it.'
                : 'Only its author and the moderators can still see it.',
            onTap: guard.can(Permission.moderate) ? () => context.push(Routes.moderation) : null,
          ),
        ),
      ),
    );
  }
}

/// Reminds someone that they have already reported this.
class ReportedNote extends ConsumerWidget {
  const ReportedNote(this.post, {super.key});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(guardProvider.select((guard) => guard.user?.id));
    if (!post.reports.containsKey(me)) return const SizedBox.shrink();
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Row(
        children: [
          Icon(Icons.flag_rounded, size: 17, color: c.inkSoft),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'You reported this. A moderator will look at it.',
              style: Type.small.soft(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// A post that was deleted, was taken down, or never existed. Which of them is
/// nobody's business.
class NoSuchPost extends StatelessWidget {
  const NoSuchPost({super.key});

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'This post is not here',
    children: [
      EmptyState(
        title: 'Nothing to read on this page',
        message: 'There is more at the campfire.',
        scene: EmptyState.quiet.copyWith(hour: 21),
        action: 'Go to the campfire',
        onAction: () => context.go(Routes.campfire),
      ),
    ],
  );
}
