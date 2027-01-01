import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/kept_words.dart';
import '../../common/person.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/unsent.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'byline.dart';
import 'voice.dart';
import 'writing.dart';

/// One comment. A [fresh] one still glows, like anything that has just come
/// off the fire.
class CommentLine extends ConsumerWidget {
  const CommentLine(this.comment, {this.fresh = false, super.key});

  final Comment comment;
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final user = ref.watch(userByIdProvider(comment.authorId));
    final line = Padding(
      padding: Space.pageOf(context).copyWith(top: 11, bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonAvatar(comment.authorId, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(nameOf(user), style: Type.smallStrong.ink(context)),
                    Text(
                      [
                        if (user != null && user.role.index > Role.member.index) user.role.label,
                        Format.ago(comment.at, ref.watch(clockProvider)()),
                      ].join('  ·  '),
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(comment.text, style: Type.body.ink(context)),
              ],
            ),
          ),
        ],
      ),
    );
    if (!fresh) return line;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1800),
      builder: (context, t, child) {
        final rise = Motion.reduced(context) ? 0.0 : 18 * (1 - Motion.ascend.transform(t));
        return ColoredBox(
          color: c.sun.withValues(alpha: .26 * (1 - Curves.easeInOut.transform(t))),
          child: Transform.translate(offset: Offset(0, rise), child: child),
        );
      },
      child: line,
    );
  }
}

/// Where a comment is written. Whoever cannot write finds the reason here
/// instead, and what to do about it.
class ReplyDock extends ConsumerStatefulWidget {
  const ReplyDock(this.post, {required this.focus, required this.onSent, super.key});

  final Post post;
  final FocusNode focus;
  final ValueChanged<Comment> onSent;

  @override
  ConsumerState<ReplyDock> createState() => _ReplyDockState();
}

class _ReplyDockState extends ConsumerState<ReplyDock> {
  late final KeptWords _words;

  @override
  void initState() {
    super.initState();
    _words = KeptWords(ref.read(unsentProvider.notifier), 'post/${widget.post.id}');
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _send() {
    final comment = attempt(
      context,
      () => ref.read(postsProvider.notifier).comment(widget.post.id, _words.text),
    );
    if (comment == null) return;
    Haptics.land();
    _words.clear();
    widget.focus.unfocus();
    widget.onSent(comment);
  }

  @override
  Widget build(BuildContext context) => BottomDock(
    child: switch (ref.watch(voiceProvider)) {
      Voice.open => _field(context),
      Voice.closed => const _Silent(
        Icons.nights_stay_rounded,
        'The campfire is closed for now. You can read, but not write.',
      ),
      Voice.paused => const _Silent(
        Icons.pause_rounded,
        'Your account is paused. You can read, but not write.',
      ),
      Voice.notReady => TrailRow(
        icon: Icons.hiking_rounded,
        title: 'Want to write here too?',
        detail: stepsLine(ref.watch(stepsDoneProvider)),
        onTap: () => context.push(Routes.trailReady),
      ),
    },
  );

  Widget _field(BuildContext context) {
    final c = context.palette;
    final hint = switch (widget.post.kind) {
      PostKind.story => 'Write a comment',
      PostKind.question => 'Write an answer',
      PostKind.buddy => 'Ask, or say where to meet',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WritingNote(words: _words, limit: commentLimit, padding: const EdgeInsets.only(bottom: 10)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: hint,
                child: TextField(
                  controller: _words,
                  focusNode: widget.focus,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(commentLimit)],
                  style: Type.body.ink(context),
                  decoration: InputDecoration(
                    hint: ExcludeSemantics(child: Text(hint, maxLines: 1)),
                    fillColor: c.sunken,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: _words,
              builder: (context, value, _) {
                final ready = value.text.trim().isNotEmpty;
                return Padding(
                  padding: const EdgeInsets.only(left: 10, bottom: 1),
                  child: RoundAction(
                    icon: Icons.arrow_upward_rounded,
                    label: 'Send',
                    active: ready,
                    onPressed: ready ? _send : null,
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _Silent extends StatelessWidget {
  const _Silent(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(icon, size: 23, color: context.palette.inkSoft),
        const SizedBox(width: 13),
        Expanded(child: Text(text, style: Type.small.soft(context))),
      ],
    ),
  );
}
