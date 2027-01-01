import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/person.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access.dart';
import 'byline.dart';
import 'post_actions.dart';
import 'post_menu.dart';
import 'post_picture.dart';
import 'ride.dart';
import 'seats.dart';
import 'ticket.dart';
import 'writing.dart';

/// A plan to travel together, as a ticket for the feed.
class PlanTicket extends StatelessWidget {
  const PlanTicket(this.post, {required this.open, required this.hold, super.key});

  final Post post;

  /// Goes to the post.
  final VoidCallback open;

  /// Opens its menu.
  final VoidCallback hold;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      TicketPaper(
        stub: Pressable(
          onTap: open,
          onLongPress: hold,
          depth: .012,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 40),
                  child: Byline.of(post, named: false),
                ),
                const SizedBox(height: 16),
                FromTo(from: post.buddy!.fromCity, trekId: post.trekId),
              ],
            ),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Pressable(
              onTap: open,
              onLongPress: hold,
              depth: .012,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PlanFacts(post.buddy!),
                    if (post.trekId case final id?) ...[const SizedBox(height: 15), AccessTag(id)],
                    const SizedBox(height: 13),
                    Text(
                      post.text,
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                      style: Type.body.soft(context),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 12, 12),
              child: PostActions(post, onComments: open, end: SeatButton(post)),
            ),
          ],
        ),
      ),
      Positioned(top: 12, right: 7, child: PostMenuButton(post)),
    ],
  );
}

/// The same plan on the page of plans, where the ride itself comes first and
/// everything is about getting into it.
class RideTicket extends ConsumerStatefulWidget {
  const RideTicket(this.post, {required this.open, required this.hold, super.key});

  final Post post;
  final VoidCallback open;
  final VoidCallback hold;

  @override
  ConsumerState<RideTicket> createState() => _RideTicketState();
}

class _RideTicketState extends ConsumerState<RideTicket> {
  final _ride = GlobalKey();

  /// Someone climbing in is worth seeing, and the button that does it may be a
  /// good way below the ride.
  void _look() {
    final ride = _ride.currentContext;
    if (ride == null) return;
    Scrollable.ensureVisible(
      ride,
      duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
      curve: Motion.cross,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  @override
  Widget build(BuildContext context) {
    final RideTicket(:post, :open, :hold) = widget;
    final author = ref.watch(userByIdProvider(post.authorId));
    final mine = ref.watch(currentUserProvider.select((user) => user?.id)) == post.authorId;
    return TicketPaper(
      stub: Pressable(
        onTap: open,
        onLongPress: hold,
        depth: .012,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: _ride,
              height: 176,
              child: PictureFlight(
                post: post,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Corners.card)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PlanRide(post),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        height: RidgeEdge.height,
                        child: RidgeEdge(
                          color: context.palette.surface,
                          seed: post.id.hashCode % 23,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
              child: FromTo(from: post.buddy!.fromCity, trekId: post.trekId),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Pressable(
              onTap: open,
              onLongPress: hold,
              depth: .012,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PlanFacts(post.buddy!, dated: false),
                  if (post.trekId case final id?) ...[const SizedBox(height: 15), AccessTag(id)],
                  const SizedBox(height: 18),
                  Byline.of(post, named: false, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    post.text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Type.body.soft(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SideBySide(
              children: [
                if (!mine) SeatButton(post, wide: true, onSeated: _look),
                QuietButton(
                  label: mine ? 'Open the comments' : 'Ask ${author?.firstName ?? 'them'}',
                  icon: Icons.mode_comment_outlined,
                  expand: true,
                  onPressed: open,
                ),
              ],
            ),
            // Under the buttons, so that they stay where the finger is.
            Company(post),
          ],
        ),
      ),
    );
  }
}

/// Two buttons next to each other, or under each other once the letters are too
/// large for that.
class SideBySide extends StatelessWidget {
  const SideBySide({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final each = (box.maxWidth - 10 * (children.length - 1)) / children.length;
      return each / MediaQuery.textScalerOf(context).scale(1) < 128
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  child,
                ],
              ],
            )
          : Row(
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: child),
                ],
              ],
            );
    },
  );
}

/// The names of whoever has a seat, for those who have one themselves. Where
/// someone will be next Friday is nobody else's business.
class Company extends ConsumerWidget {
  const Company(this.post, {super.key});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider.select((user) => user?.id));
    final joined = post.buddy!.joined;
    final mine = post.authorId == me;
    final inIt = mine || joined.contains(me);
    final others = [
      for (final id in joined)
        if (id != me) id,
    ];
    final names = listed([
      for (final id in others) ref.watch(userByIdProvider(id))?.firstName ?? 'someone',
    ]);
    final be = others.length == 1 ? 'is' : 'are';
    return AnimatedSize(
      duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
      curve: Motion.ascend,
      alignment: Alignment.topCenter,
      child: !inIt
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.palette.sunken,
                  borderRadius: Corners.controlAll,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(
                    children: [
                      if (others.isEmpty)
                        Icon(
                          mine ? Icons.hourglass_empty_rounded : Icons.event_seat_rounded,
                          size: 22,
                          color: context.palette.ink,
                        )
                      else
                        AvatarStackOf(others),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Text(switch ((mine, others.isEmpty)) {
                          (true, true) => 'Nobody has joined yet. Their names will show here.',
                          (true, false) => '$names $be coming with you.',
                          (false, true) => 'You have a seat. Say in the comments where to meet.',
                          (false, false) =>
                            'You have a seat, and $names $be coming too. '
                                'Say in the comments where to meet.',
                        }, style: Type.small.copyWith(height: 1.35).ink(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// A few faces, overlapping.
class AvatarStackOf extends StatelessWidget {
  const AvatarStackOf(this.ids, {this.size = 30, super.key});

  final List<String> ids;
  final double size;

  static const _most = 4;

  @override
  Widget build(BuildContext context) {
    final shown = ids.take(_most).toList();
    return SizedBox(
      width: size + (shown.length - 1) * size * .66,
      height: size,
      child: Stack(
        children: [
          for (final (i, id) in shown.indexed)
            Positioned(
              left: i * size * .66,
              child: PersonAvatar(id, size: size),
            ),
        ],
      ),
    );
  }
}
