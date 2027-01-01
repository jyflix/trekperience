import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/guard.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'photos.dart';

/// What can be done about a post: its author may delete it, everyone else may
/// report it. [onGone] runs once it has been deleted.
Future<void> showPostMenu(
  BuildContext context,
  WidgetRef ref,
  Post post, {
  VoidCallback? onGone,
}) async {
  final guard = ref.read(guardProvider);
  final mine = guard.user?.id == post.authorId;
  final author = ref.read(userByIdProvider(post.authorId));
  final reported = post.reports.containsKey(guard.user?.id);
  final choice = await showTrailSheet<VoidCallback>(
    context,
    title: mine ? 'Your post' : '${author?.firstName ?? 'This'}${author == null ? '' : "'s"} post',
    builder: (sheet) {
      void pick(VoidCallback next) => Navigator.of(sheet).pop(next);
      return Column(
        children: [
          if (mine)
            TrailRow(
              icon: Icons.delete_outline_rounded,
              title: 'Delete this post',
              detail: 'It disappears for everyone.',
              danger: true,
              onTap: () => pick(() => _confirmDelete(context, ref, post, onGone)),
            )
          else
            TrailRow(
              icon: Icons.flag_outlined,
              title: reported ? 'Change your report' : 'Report this post',
              detail: reported
                  ? 'You said: ${post.reports[guard.user?.id]}'
                  : 'A moderator reads it. ${author?.firstName ?? 'The author'} is not told who reported.',
              onTap: () => pick(() => _askWhy(context, ref, post)),
            ),
          if (guard.can(Permission.moderate))
            TrailRow(
              icon: Icons.shield_outlined,
              title: 'Open moderation',
              detail: post.reports.isEmpty
                  ? 'Nobody has reported this post.'
                  : 'Reported by ${Format.plural(post.reports.length, 'person', 'people')}.',
              onTap: () => pick(() => context.push(Routes.moderation)),
            ),
        ],
      );
    },
  );
  if (context.mounted) choice?.call();
}

/// The button that opens the same menu as a long press.
class PostMenuButton extends ConsumerWidget {
  const PostMenuButton(
    this.post, {
    this.onScene = false,
    this.round = false,
    this.flush = false,
    this.onGone,
    super.key,
  });

  final Post post;

  /// On top of a picture.
  final bool onScene;

  /// In a bar, next to other round buttons.
  final bool round;

  /// Against the edge of the text instead of in the middle of its own square.
  final bool flush;
  final VoidCallback? onGone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void show() => showPostMenu(context, ref, post, onGone: onGone);
    if (onScene || round) {
      return RoundAction(
        icon: Icons.more_horiz_rounded,
        label: 'More about this post',
        onScene: onScene,
        onPressed: show,
      );
    }
    return Pressable(
      onTap: show,
      depth: .1,
      label: 'More about this post',
      focusRadius: BorderRadius.circular(23),
      child: SizedBox.square(
        dimension: 46,
        child: Align(
          alignment: flush ? Alignment.centerRight : Alignment.center,
          child: Icon(Icons.more_horiz_rounded, size: 23, color: context.palette.inkSoft),
        ),
      ),
    );
  }
}

Future<void> _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  Post post,
  VoidCallback? onGone,
) async {
  final sure = await showTrailSheet<bool>(
    context,
    title: 'Delete this post?',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [
            if (post.comments.isNotEmpty)
              'Its ${Format.plural(post.comments.length, 'comment')} will go with it.',
            if (post.buddy case final plan? when plan.joined.isNotEmpty)
              '${Format.plural(plan.joined.length, 'person is', 'people are')} counting on this '
                  'plan, so tell them first.',
            'It cannot be brought back.',
          ].join(' '),
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 20),
        SunButton(label: 'Delete it', danger: true, onPressed: () => Navigator.of(sheet).pop(true)),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Keep it',
          expand: true,
          onPressed: () => Navigator.of(sheet).pop(false),
        ),
      ],
    ),
  );
  if (!(sure ?? false) || !context.mounted) return;
  if (!attemptDo(context, () => ref.read(postsProvider.notifier).remove(post.id))) return;
  if (post.photo case final photo?) ref.read(photoSourceProvider).forget(photo).ignore();
  showToast(context, 'Your post is gone.', icon: Icons.check_rounded);
  onGone?.call();
}

/// Why people usually report something.
const reportReasons = [
  'Advice that could hurt someone',
  'Selling something, or a scam',
  'Rude or hurtful',
  'Shows someone who did not agree to it',
  'Breaks park or permit rules',
];

Future<void> _askWhy(BuildContext context, WidgetRef ref, Post post) async {
  final reason = await showTrailSheet<String>(
    context,
    title: 'What is wrong with it?',
    builder: (_) => _ReportForm(ref.read(guardProvider).user?.id, post),
  );
  if (reason == null || !context.mounted) return;
  final sent = attemptDo(context, () => ref.read(postsProvider.notifier).report(post.id, reason));
  if (sent) {
    showToast(context, 'Thank you. A moderator will look at it.', icon: Icons.flag_rounded);
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm(this.me, this.post);

  final String? me;
  final Post post;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  static const _other = 'Something else';

  final _words = TextEditingController();
  String? _picked;

  @override
  void initState() {
    super.initState();
    final before = widget.post.reports[widget.me];
    if (before == null) return;
    _picked = reportReasons.contains(before) ? before : _other;
    if (_picked == _other) _words.text = before;
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String? get _reason =>
      _picked == _other ? (_words.text.trim().isEmpty ? null : _words.text.trim()) : _picked;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final reason in const [...reportReasons, _other])
          Pressable(
            onTap: () => setState(() => _picked = reason),
            selected: _picked == reason,
            depth: .015,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                children: [
                  Icon(
                    _picked == reason
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 23,
                    color: _picked == reason ? c.ink : c.inkFaint,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        reason,
                        style: (_picked == reason ? Type.bodyStrong : Type.body).ink(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_picked == _other) ...[
          const SizedBox(height: 8),
          Entry(
            label: 'In your own words',
            controller: _words,
            autofocus: true,
            lines: 2,
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 18),
        SunButton(
          label: 'Send the report',
          onPressed: switch (_reason) {
            final reason? => () => Navigator.of(context).pop(reason),
            null => null,
          },
        ),
      ],
    );
  }
}
