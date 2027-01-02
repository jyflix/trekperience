import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/hold_still.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'flag_band.dart';
import 'flag_words.dart';
import 'person_record.dart';
import 'reason_sheet.dart';
import 'reported_post.dart';

/// Posts that somebody flagged, with what they said about them, and the ones
/// that were taken down.
class ModerationScreen extends ConsumerStatefulWidget {
  const ModerationScreen({super.key});

  @override
  ConsumerState<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends ConsumerState<ModerationScreen> {
  bool _down = false;

  /// Already dealt with, but still on their way off the screen.
  final _leaving = <String, ({Post post, WayOut way})>{};

  /// How many have begun to close their place. The others move up then, and a
  /// thumb that is on its way would decide about the wrong one.
  int _folds = 0;

  void _send(Post post, WayOut way, void Function(PostsNotifier posts) act, String said) {
    setState(() => _leaving[post.id] = (post: post, way: way));
    if (attemptDo(context, () => act(ref.read(postsProvider.notifier)))) {
      showToast(context, said);
    } else {
      setState(() => _leaving.remove(post.id));
    }
  }

  void _keep(Post post) => _send(
    post,
    WayOut.kept,
    (posts) => posts.restore(post.id),
    'It stays. The reports are gone.',
  );

  Future<void> _takeDown(Post post) async {
    final name = ref.read(userByIdProvider(post.authorId))?.firstName;
    final reason = await askReason(
      context,
      title: 'Take this post down?',
      explain: name == null
          ? 'Only the moderators will still see it.'
          : 'Only $name and the moderators will still see it. $name reads the reason, and never '
                'who reported it.',
      // Not the words of the people who reported it: those could give them away.
      ideas: const [
        'Selling something, or a scam',
        'Advice that could hurt someone',
        'Rude or hurtful to others',
      ],
      action: 'Take it down',
    );
    if (reason == null || !mounted) return;
    _send(
      post,
      WayOut.folded,
      (posts) => posts.hide(post.id, reason),
      name == null ? 'Taken down.' : 'Taken down. $name has been told why.',
    );
  }

  void _bringBack(Post post) =>
      _send(post, WayOut.kept, (posts) => posts.restore(post.id), 'It is back at the campfire.');

  /// What the store has, and what is still leaving, in the order it was in.
  List<Post> _shown(List<Post> posts, {required bool down}) =>
      [
        for (final post in posts)
          if (!_leaving.containsKey(post.id)) post,
        for (final gone in _leaving.values)
          if (gone.post.hidden == down) gone.post,
      ]..sort((a, b) {
        final byReports = down ? 0 : b.reports.length.compareTo(a.reports.length);
        return byReports != 0 ? byReports : b.at.compareTo(a.at);
      });

  @override
  Widget build(BuildContext context) {
    final reported = ref.watch(reportedPostsProvider);
    final hidden = ref.watch(hiddenPostsProvider);
    final shown = _shown(_down ? hidden : reported, down: _down);
    return TrailPage(
      title: 'Campfire posts',
      lede: 'An author hears why a post was taken down, and never who reported it.',
      children: [
        const FlagBands(only: [PlatformFlag.campfire]),
        Segments(
          options: {
            false: reported.isEmpty ? 'Reported' : 'Reported, ${reported.length}',
            true: hidden.isEmpty ? 'Taken down' : 'Taken down, ${hidden.length}',
          },
          value: _down,
          // Nobody is there to see the rest of them leave.
          onChanged: (down) => setState(() {
            _down = down;
            _leaving.clear();
          }),
        ),
        const SizedBox(height: 20),
        if (shown.isEmpty)
          _down
              ? const EmptyState(
                  title: 'Nothing was taken down',
                  message: 'A post you take down waits here, in case you change your mind.',
                )
              : EmptyState(
                  title: 'Nothing is reported',
                  message: 'When somebody flags a post it comes here with their reason.',
                  scene: EmptyState.quiet.copyWith(hour: 20.5),
                ),
        for (final post in shown)
          HoldStill(
            key: ValueKey((post.id, _down)),
            of: _folds,
            moment: Duration(
              milliseconds: _leaving.values.any((gone) => gone.way == WayOut.folded) ? 1200 : 700,
            ),
            child: ReportedPost(
              post,
              leaving: _leaving[post.id]?.way,
              onFold: () => setState(() => _folds++),
              onGone: () => setState(() => _leaving.remove(post.id)),
              foot: [
                if (post.takedown case final takedown?) _Why(takedown),
                _Author(post.authorId),
                const SizedBox(height: 6),
                if (_down)
                  QuietButton(
                    label: 'Bring it back',
                    icon: Icons.undo_rounded,
                    expand: true,
                    onPressed: () => _bringBack(post),
                  )
                else
                  _KeepOrNot(onKeep: () => _keep(post), onTakeDown: () => _takeDown(post)),
              ],
            ),
          ),
      ],
    );
  }
}

/// What a post was taken down for, by whom and when.
class _Why extends ConsumerWidget {
  const _Why(this.takedown);

  final Takedown takedown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Takedown(:reason, :byId, :at) = takedown;
    final by = byId == null ? null : ref.watch(userByIdProvider(byId))?.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              reason.isEmpty ? 'No reason was written down.' : reason,
              style: Type.bodyStrong.ink(context),
            ),
            if (at != null) ...[
              const SizedBox(height: 3),
              Text(
                [
                  by == null ? 'Taken down' : 'Taken down by $by',
                  Format.ago(at, ref.watch(clockProvider)()),
                ].join(', '),
                style: Type.small.soft(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Whether this is the first time, which is what decides most cases.
class _Author extends ConsumerWidget {
  const _Author(this.userId);

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userByIdProvider(userId));
    if (user == null) return const SizedBox.shrink();
    final record = ref.watch(personRecordProvider(userId));
    return TrailRow(
      icon: Icons.person_outline_rounded,
      title: 'About ${user.firstName}',
      detail: [
        if (user.suspended) 'Suspended',
        Format.plural(record.posts, 'post'),
        record.takenDown == 0 ? 'none taken down' : '${record.takenDown} taken down',
      ].join(', '),
      onTap: () => context.push(Routes.person(userId)),
    );
  }
}

class _KeepOrNot extends StatelessWidget {
  const _KeepOrNot({required this.onKeep, required this.onTakeDown});

  final VoidCallback onKeep;
  final VoidCallback onTakeDown;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.35,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: QuietButton(label: 'Keep it', onPressed: onKeep, expand: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: QuietButton(
              label: 'Take it down',
              danger: true,
              onPressed: onTakeDown,
              expand: true,
            ),
          ),
        ],
      ),
    ),
  );
}
