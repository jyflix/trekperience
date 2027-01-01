import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'byline.dart';
import 'plan_ticket.dart';
import 'post_actions.dart';
import 'post_menu.dart';
import 'post_notes.dart';
import 'post_picture.dart';

/// One post in the feed. What it is decides how it looks: a story with a
/// picture is a card, a question is large plain words, and a plan to travel
/// together is a ticket.
class PostCard extends ConsumerWidget {
  const PostCard(this.post, {super.key});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => context.push(Routes.post(post.id));
    void hold() {
      Haptics.land();
      showPostMenu(context, ref, post);
    }

    return switch (post.kind) {
      PostKind.buddy => PlanTicket(post, open: open, hold: hold),
      _ when post.hasPicture => _Picture(post, open: open, hold: hold),
      _ => _Words(post, open: open, hold: hold),
    };
  }
}

/// The feed is a place to browse; the whole of a long story is one tap away.
const _lines = 8;

class _Picture extends StatelessWidget {
  const _Picture(this.post, {required this.open, required this.hold});

  final Post post;
  final VoidCallback open, hold;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final height = box.maxWidth * .6;
      return DecoratedBox(
        decoration: BoxDecoration(color: context.palette.surface, borderRadius: Corners.cardAll),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Pressable(
                  onTap: open,
                  onLongPress: hold,
                  depth: .015,
                  focusRadius: Corners.cardAll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: height,
                        child: PictureFlight(
                          post: post,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(Corners.card),
                            ),
                            child: PostPicture.of(post),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 2, 58, 0),
                        child: Byline.of(post, named: false),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 13, 18, 4),
                        child: Text(
                          post.text,
                          maxLines: _lines,
                          overflow: TextOverflow.ellipsis,
                          style: Type.body.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ReportedNote(post),
                      PostActions(post, onComments: open),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(top: height, right: 7, child: PostMenuButton(post)),
          ],
        ),
      );
    },
  );
}

class _Words extends StatelessWidget {
  const _Words(this.post, {required this.open, required this.hold});

  final Post post;
  final VoidCallback open, hold;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: open,
            onLongPress: hold,
            depth: .012,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(padding: const EdgeInsets.only(right: 48), child: Byline.of(post)),
                const SizedBox(height: 13),
                post.kind == PostKind.question
                    // Large to begin with, so it need not grow as much.
                    ? MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Text(
                          post.text,
                          maxLines: _lines,
                          overflow: TextOverflow.ellipsis,
                          style: Type.title.copyWith(fontSize: 23, height: 1.22).ink(context),
                        ),
                      )
                    : Text(
                        post.text,
                        maxLines: _lines,
                        overflow: TextOverflow.ellipsis,
                        style: Type.body.copyWith(fontSize: 17).ink(context),
                      ),
                if (post.kind == PostKind.question && post.comments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _BestAnswer(post.comments),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          ReportedNote(post),
          PostActions(post, onComments: open),
        ],
      ),
      Positioned(top: -2, right: 0, child: PostMenuButton(post, flush: true)),
    ],
  );
}

/// A leader's answer if there is one, otherwise the latest.
class _BestAnswer extends ConsumerWidget {
  const _BestAnswer(this.comments);

  final List<Comment> comments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(usersProvider);
    AppUser? by(Comment c) => users.where((u) => u.id == c.authorId).firstOrNull;
    final answer = comments.lastWhere(
      (c) => by(c)?.role == Role.leader,
      orElse: () => comments.last,
    );
    final author = by(answer);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PersonAvatar(answer.authorId, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${author?.firstName ?? 'Someone'}'
                        '${author?.role == Role.leader ? ', trek leader' : ''}  ',
                    style: Type.smallStrong.ink(context),
                  ),
                  TextSpan(text: answer.text),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Type.small.copyWith(fontSize: 14.5).soft(context),
            ),
          ),
        ),
      ],
    );
  }
}
