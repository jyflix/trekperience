import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/ui/controls.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'voice.dart';

/// Where someone stands with a plan to travel together.
enum Seat {
  /// It is their own plan.
  mine,
  taken,
  free,
  full,

  /// The day has passed.
  gone,
}

Seat seatOf(Post post, String? me, DateTime now) {
  final plan = post.buddy!;
  if (now.daysUntil(plan.date) < 0) return Seat.gone;
  if (post.authorId == me) return Seat.mine;
  if (plan.joined.contains(me)) return Seat.taken;
  return plan.seatsLeft > 0 ? Seat.free : Seat.full;
}

/// Takes a seat or gives it back, in one tap.
class SeatButton extends ConsumerWidget {
  const SeatButton(this.post, {this.main = false, this.wide = false, this.onSeated, super.key});

  final Post post;

  /// Whether this is the one thing to do on the screen.
  final bool main;

  /// Whether it takes all the room it is given.
  final bool wide;

  /// Runs after someone has sat down or got up.
  final VoidCallback? onSeated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider.select((user) => user?.id));
    final posts = ref.read(postsProvider.notifier);
    void join() {
      if (!mayAdd(context, ref)) return;
      if (!attemptDo(context, () => posts.joinBuddy(post.id))) return;
      Haptics.land();
      onSeated?.call();
    }

    void leave() {
      if (attemptDo(context, () => posts.leaveBuddy(post.id))) onSeated?.call();
    }

    return switch (seatOf(post, me, ref.watch(clockProvider)())) {
      Seat.free when main => SunButton(label: 'Take a seat', onPressed: join),
      Seat.free => QuietButton(label: 'Take a seat', expand: wide, onPressed: join),
      Seat.taken => QuietButton(label: 'Give up my seat', expand: main || wide, onPressed: leave),
      Seat.full => QuietButton(label: 'Full', expand: main || wide, onPressed: null),
      Seat.gone => QuietButton(label: 'They have left', expand: main || wide, onPressed: null),
      Seat.mine => const SizedBox.shrink(),
    };
  }
}
