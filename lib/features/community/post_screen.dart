import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/trek_stone.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/posts.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'access.dart';
import 'byline.dart';
import 'comments.dart';
import 'photos.dart';
import 'plan_ticket.dart';
import 'post_menu.dart';
import 'post_notes.dart';
import 'post_picture.dart';
import 'ride.dart';
import 'seats.dart';
import 'shabash.dart';
import 'ticket.dart';

/// One post on its own page, with everything that was said about it.
class PostScreen extends ConsumerStatefulWidget {
  const PostScreen({required this.postId, super.key});

  final String postId;

  @override
  ConsumerState<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends ConsumerState<PostScreen> {
  final _scroll = ScrollController();
  final _reply = FocusNode();
  final _newest = GlobalKey();

  /// The comment just written here.
  String? _fresh;

  /// What to keep showing while the page of a deleted post closes.
  Post? _deleted;

  @override
  void dispose() {
    _scroll.dispose();
    _reply.dispose();
    super.dispose();
  }

  Duration _unless(Duration duration) => Motion.reduced(context) ? Duration.zero : duration;

  void _sent(Comment comment) {
    setState(() => _fresh = comment.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final line = _newest.currentContext;
      if (!mounted || line == null) return;
      Scrollable.ensureVisible(
        line,
        duration: _unless(Motion.settle),
        curve: Motion.cross,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Back up to the ride, where somebody is climbing in.
  void _look() => _scroll.animateTo(
    0,
    duration: _unless(const Duration(milliseconds: 420)),
    curve: Motion.cross,
  );

  void _gone(Post post) {
    setState(() => _deleted = post);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final post = ref.watch(postByIdProvider(widget.postId)) ?? _deleted;
    if (post == null) return const NoSuchPost();
    final trek = post.trekId == null ? null : ref.watch(trekByIdProvider(post.trekId!));
    final comments = post.comments;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                _top(post, trek),
                SliverPadding(
                  padding: Space.page,
                  sliver: SliverList.list(
                    children: [
                      if (post.hidden) HiddenNote(post),
                      const SizedBox(height: 6),
                      Byline.of(post, named: !_hasHeader(post), size: 46),
                      const SizedBox(height: 16),
                      Text(post.text, style: _style(post).ink(context)),
                      if (post.buddy case final plan?) ..._plan(post, plan),
                      const SizedBox(height: 12),
                      ReportedNote(post),
                      Align(alignment: Alignment.centerLeft, child: ShabashButton(post, size: 40)),
                      if (trek != null) ...[
                        const SizedBox(height: 14),
                        TrekLine(trek: trek, onTap: () => context.push(Routes.trek(trek.id))),
                      ],
                      SectionTitle(
                        _heading(post),
                        padding: const EdgeInsets.only(top: 34, bottom: 4),
                      ),
                      if (!post.hidden && (post.buddy != null || comments.isEmpty))
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 6),
                          child: Text(switch (post.kind) {
                            PostKind.buddy =>
                              'Settle the rest here. Everyone can read it, so keep phone '
                                  'numbers out.',
                            PostKind.question => 'If you know, tell them.',
                            PostKind.story => 'Were you there too?',
                          }, style: Type.body.soft(context)),
                        ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 30),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final comment in comments)
                          CommentLine(
                            comment,
                            key: comment == comments.last ? _newest : ValueKey(comment.id),
                            fresh: comment.id == _fresh,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!post.hidden) ReplyDock(post, focus: _reply, onSent: _sent),
        ],
      ),
    );
  }

  static bool _hasHeader(Post post) => post.hasPicture || post.buddy != null;

  static TextStyle _style(Post post) => switch (post.kind) {
    PostKind.question => Type.display.copyWith(fontSize: 27, height: 1.18),
    _ => Type.body.copyWith(fontSize: 18.5),
  };

  static String _heading(Post post) {
    final n = post.comments.length;
    return switch (post.kind) {
      PostKind.question => n == 0 ? 'No answer yet' : Format.plural(n, 'answer'),
      PostKind.buddy => 'Arrange it here',
      PostKind.story => n == 0 ? 'No comments yet' : Format.plural(n, 'comment'),
    };
  }

  Widget _top(Post post, Trek? trek) {
    if (!_hasHeader(post)) {
      return TrailBar(
        title: post.kind.label,
        actions: [PostMenuButton(post, round: true, onGone: () => _gone(post))],
      );
    }
    return SceneHeader(
      // A photo brings its own light, so the words on it are always white.
      scene: post.scene ?? (post.photo == null ? sceneOf(ref, post.trekId) : _unlit),
      // A ride needs room below its title, also on a short screen.
      height: math.max(
        MediaQuery.sizeOf(context).height * (post.photo == null ? .40 : .48),
        post.buddy == null ? 0 : 320,
      ),
      kicker: switch (post.buddy) {
        // Above the name instead of in front of it, so that both always fit.
        final plan? => Text('From ${plan.fromCity} to', style: Type.bodyStrong),
        null => trek == null ? null : Text(trek.devanagari, style: Type.hindi(15, weight: 600)),
      },
      title: trek?.name ?? (post.buddy == null ? post.kind.label : 'The trailhead'),
      actions: [PostMenuButton(post, onScene: true, onGone: () => _gone(post))],
      wrapScene: (diorama) => PictureFlight(
        post: post,
        child: switch (post) {
          Post(buddy: _?) => PlanRide(post, backdrop: diorama),
          Post(:final photo?) => PhotoFile(photo),
          _ => diorama,
        },
      ),
    );
  }

  static const _unlit = SceneSpec(seed: 7, land: Landform.rolling, ground: Ground.meadow, hour: 22);

  List<Widget> _plan(Post post, BuddyPlan plan) => [
    const SizedBox(height: 22),
    PlanFacts(plan),
    if (post.trekId case final id?) ...[const SizedBox(height: 18), AccessTag(id, note: true)],
    const SizedBox(height: 20),
    SeatButton(post, main: true, onSeated: _look),
    Company(post),
    const SizedBox(height: 8),
  ];
}
