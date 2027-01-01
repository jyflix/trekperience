import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/account_switcher.dart';
import '../../common/trek_stone.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access_note.dart';
import 'trip_words.dart';

/// Why booking is not possible for this person, or this trek, or today.
enum BookingStop {
  noTrek,
  closed,
  signedOut,
  suspended,
  notReady,
  otherRole,
  paused,
  noDates;

  /// The first thing in the way, or null when the flow can start.
  static BookingStop? of(WidgetRef ref, Trek? trek) {
    final me = ref.watch(currentUserProvider);
    if (trek == null || trek.status != TrekStatus.live) return noTrek;
    if (trek.isClosed) return closed;
    if (me == null) return signedOut;
    if (me.suspended) return suspended;
    if (me.role == Role.explorer) return notReady;
    if (!RolePolicy.can(me.role, Permission.bookTreks)) return otherRole;
    if (!ref.watch(flagsProvider).bookingOpen) return paused;
    if (ref.watch(openBatchesForProvider(trek.id)).isEmpty) return noDates;
    return null;
  }
}

/// Stands where the booking flow would be: says what is in the way, and what
/// to do about it.
class BookingGate extends ConsumerWidget {
  const BookingGate({required this.stop, required this.trek, super.key});

  final BookingStop stop;
  final Trek? trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final name = trek?.name ?? 'This trek';
    void explore() => context.go(Routes.explore);
    final (title, message, action, onAction) = switch (stop) {
      BookingStop.noTrek => (
        'This trek is not listed',
        'It may have been taken down. Everything that is listed is on Explore.',
        'See all treks',
        explore,
      ),
      BookingStop.closed => (
        '$name is closed',
        'Nobody can book it until the authorities open it again.',
        'See all treks',
        explore,
      ),
      BookingStop.signedOut => (
        'Sign in to book',
        'A seat needs a name on it.',
        'Sign in',
        () => context.go(Routes.signIn),
      ),
      BookingStop.suspended => (
        'Your account is paused',
        'You cannot book while it is. You can still see your trips and send an SOS.',
        'My trips',
        () => context.push(Routes.trips),
      ),
      BookingStop.notReady => (
        'Get trail-ready first',
        'Leaders need to know who is coming, whom to ring, and that you are fit to go. '
            'You do it once.',
        'Get trail-ready',
        () => context.push(Routes.trailReady),
      ),
      BookingStop.otherRole => (
        'Booking is for trekkers',
        'You are signed in as ${(me?.role ?? Role.explorer).withArticle}. To take a seat '
            'yourself, come back with a trekker account.',
        'Change account',
        () => showAccountSwitcher(context),
      ),
      BookingStop.paused => (
        'Booking is paused for now',
        'No seats are being sold at the moment. Dates and prices are still on the trek\'s page.',
        'Back to $name',
        () => context.canPop() ? context.pop() : context.go(Routes.trek(trek!.id)),
      ),
      BookingStop.noDates => (
        'No dates for $name',
        'No organiser has opened a batch. Save the trek and look again later.',
        'See all treks',
        explore,
      ),
    };
    final aboutTrek = stop == BookingStop.closed || stop == BookingStop.noDates;
    return TrailPage(
      title: trek == null ? 'Book' : 'Book $name',
      children: [
        if (trek case final trek? when aboutTrek)
          AccessNote(trek, open: stop == BookingStop.closed),
        EmptyState(
          title: title,
          message: message,
          action: action,
          onAction: onAction,
          scene: trek?.scene ?? EmptyState.quiet,
        ),
        if (stop == BookingStop.notReady && me != null) _Ready(TrailReady.of(me)),
        if (trek case final trek? when aboutTrek) _Instead(trek),
      ],
    );
  }
}

/// How far someone is with getting trail-ready.
class _Ready extends StatelessWidget {
  const _Ready(this.ready);

  final TrailReady ready;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      StoneRoad(
        stops: [
          RoadStop('You', done: ready.profile, icon: Icons.person_rounded),
          RoadStop('Contact', done: ready.emergency, icon: Icons.call_rounded),
          RoadStop('Health', done: ready.health, icon: Icons.favorite_rounded),
          RoadStop('Photo ID', done: ready.id, icon: Icons.badge_rounded),
        ],
      ),
      const SizedBox(height: 10),
      Text('${ready.done} of 4 done', style: Type.small.soft(context)),
    ],
  );
}

/// Treks that do have a seat to sell, the nearest in kind first.
class _Instead extends ConsumerWidget {
  const _Instead(this.trek);

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final found = <({Trek trek, Batch batch})>[
      for (final other in ref.watch(liveTreksProvider))
        if (other.id != trek.id)
          for (final batch in ref.watch(openBatchesForProvider(other.id)))
            if (ref.watch(seatsLeftProvider(batch.id)) > 0) ...[(trek: other, batch: batch)],
    ];
    int distance(Trek other) =>
        (other.region == trek.region ? 0 : 3) +
        (other.difficulty.index - trek.difficulty.index).abs() +
        ((other.days - trek.days).abs() > 2 ? 1 : 0);
    found.sort((a, b) {
      final kind = distance(a.trek).compareTo(distance(b.trek));
      return kind != 0 ? kind : a.batch.start.compareTo(b.batch.start);
    });
    final seen = <String>{};
    final shown = found.where((option) => seen.add(option.trek.id)).take(3).toList();
    if (shown.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('These have dates'),
        for (final option in shown)
          TrekLine(
            trek: option.trek,
            detail:
                '${Format.days(option.trek.days)}  ·  next on ${Format.day(option.batch.start)}'
                '${today.year == option.batch.start.year ? '' : ' ${option.batch.start.year}'}',
          ),
      ],
    );
  }
}
