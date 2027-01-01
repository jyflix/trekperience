import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/ui/layout.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Stands at the door of a batch's room: who is inside, and how to get in.
class RoomGate extends ConsumerWidget {
  const RoomGate(this.batchId, {super.key});

  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(batchByIdProvider(batchId));
    final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId));
    final me = ref.watch(currentUserProvider);
    final had = ref.watch(myBookingsProvider).where((booking) => booking.batchId == batchId);
    final gaveUp = had.isNotEmpty;
    // Nobody is told they gave up what was taken from them.
    final wasCancelled = gaveUp && had.every((booking) => booking.cancelledByOther);
    final leader = ref.watch(userByIdProvider(batch?.leaderId ?? ''));
    final onSale =
        batch != null &&
        trek != null &&
        !trek.isClosed &&
        batch.status == BatchStatus.open &&
        ref.watch(isLookedAfterProvider(batch.id)) &&
        ref.watch(todayProvider).daysUntil(batch.start) > 0 &&
        ref.watch(seatsLeftProvider(batch.id)) > 0;
    void seeTrek() => context.push(Routes.trek(trek!.id));

    final (title, message, action, onAction) = switch (me) {
      _ when batch == null || trek == null => (
        'There is no such room',
        'The batch is not on this phone. The rooms you are in are with your trips.',
        'My trips',
        () => context.push(Routes.trips),
      ),
      null => (
        'Sign in to see the room',
        'Each batch has a room for the people who have a seat on it.',
        'Sign in',
        () => context.go(Routes.signIn),
      ),
      AppUser(role: Role.leader || Role.organiser) when !gaveUp => (
        'This is not your batch',
        'Only its own leader, its organiser and the people with a seat can read the room.',
        'See the trek',
        seeTrek,
      ),
      _ => (
        wasCancelled
            ? 'Your booking was cancelled'
            : gaveUp
            ? 'You gave up your seat'
            : 'This room is for the batch',
        [
          gaveUp
              ? 'With the seat went the room.'
              : 'People with a seat talk here with '
                    '${leader == null ? 'each other' : '${leader.name}, who leads them'}.',
          if (onSale) 'There are seats left. Book one and you are in.',
        ].join(' '),
        onSale ? 'See this batch' : 'See the trek',
        onSale ? () => context.push(Routes.book(trek.id, batchId: batch.id)) : seeTrek,
      ),
    };
    return TrailPage(
      title: 'Batch room',
      children: [
        EmptyState(
          scene: trek?.scene ?? EmptyState.quiet,
          title: title,
          message: message,
          action: action,
          onAction: onAction,
        ),
      ],
    );
  }
}
