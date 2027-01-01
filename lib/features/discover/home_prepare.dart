import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_note.dart';
import '../../common/trek_stone.dart';
import '../../core/theme/palette.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/climb_plan.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/prepare.dart';
import '../../data/store/room.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'home_plan.dart';

/// How far along everything is for [trip], read from the store.
List<PrepState> prepOf(WidgetRef ref, Trip trip) {
  final trek = trip.trek;
  final me = ref.watch(currentUserProvider)?.id;
  final musts = ref.watch(essentialsProvider(trek.id));
  final papers = ref.watch(papersProvider(trek.id));
  final climb = ClimbPlan(
    ref.watch(trainingProvider),
    daysToGo: trip.daysToGo(ref.watch(todayProvider)),
  );
  final sorted = ref.watch(permitsDoneProvider(trek.id));
  final talked = ref.watch(roomProvider(trip.batch.id)).any((message) => message.authorId == me);
  return [
    const PrepState(Prep.pass, done: 1, of: 1),
    PrepState(Prep.room, done: talked ? 1 : 0, of: 1),
    // Out of what there is time for, not out of all eight weeks.
    PrepState(Prep.training, done: climb.climbed, of: climb.climbed + climb.left),
    if (papers.isNotEmpty)
      PrepState(Prep.permits, done: papers.where(sorted.contains).length, of: papers.length),
    // What may stay at home keeps nobody from being ready.
    PrepState(Prep.packing, done: musts.done, of: musts.all),
  ];
}

/// The road to the trailhead: what is ready, what is next, and the button that
/// does it.
class BeforeYouGo extends ConsumerWidget {
  const BeforeYouGo({required this.trip, required this.states, super.key});

  final Trip trip;
  final List<PrepState> states;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = nextPrep(states, trip.daysToGo(ref.watch(todayProvider)));
    final messages = ref.watch(roomProvider(trip.batch.id).select((all) => all.length));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Before you go', padding: EdgeInsets.only(top: 20)),
        StoneRoad(
          at: next == null ? states.length : states.indexWhere((state) => state.prep == next),
          stops: [
            for (final state in states)
              RoadStop(
                state.prep.label,
                done: state.isDone,
                icon: _icon(state.prep),
                detail: switch (state.prep) {
                  Prep.pass => Format.plural(trip.booking.heads, 'seat'),
                  Prep.room => Format.plural(messages, 'post'),
                  _ => '${state.done} of ${state.of}',
                },
                onTap: () => context.push(_path(state.prep)),
              ),
          ],
        ),
        const SizedBox(height: 22),
        SunButton(
          label: switch (next) {
            null => 'Everything is ready. Show the pass',
            Prep.packing => _toPack(),
            Prep.training => 'Train today',
            Prep.permits => 'Sort your permits',
            Prep.room => 'Say hello to your batch',
            Prep.pass => 'Show the pass',
          },
          onPressed: () => context.push(_path(next ?? Prep.pass)),
        ),
      ],
    );
  }

  String _toPack() {
    final packing = states.firstWhere((state) => state.prep == Prep.packing);
    final left = packing.of - packing.done;
    return packing.done == 0 ? 'Start packing' : 'Pack ${Format.plural(left, 'more thing')}';
  }

  String _path(Prep prep) => switch (prep) {
    Prep.pass => Routes.pass(trip.booking.id),
    Prep.room => Routes.room(trip.batch.id),
    Prep.training => Routes.training,
    Prep.permits => Routes.permits(trip.trek.id),
    Prep.packing => Routes.packing(trip.trek.id),
  };

  static IconData _icon(Prep prep) => switch (prep) {
    Prep.pass => Icons.confirmation_number_outlined,
    Prep.room => Icons.forum_outlined,
    Prep.training => Icons.directions_run_rounded,
    Prep.permits => Icons.assignment_outlined,
    Prep.packing => Icons.backpack_outlined,
  };
}

/// For the days after a trek: the way back into it.
class JustBack extends StatelessWidget {
  const JustBack(this.expedition, {super.key});

  /// One that is done, on a trek that is still listed.
  final Expedition expedition;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle('Back from the trail', padding: EdgeInsets.only(top: 20, bottom: 4)),
      TrekLine(
        trek: expedition.trek!,
        detail: '${Format.km(expedition.km)} on foot. See the walk again',
        trailing: Icon(Icons.play_arrow_rounded, color: context.palette.inkSoft, size: 26),
        onTap: () => context.push(Routes.recap(expedition.stampedBy!.id)),
      ),
    ],
  );
}

/// Trips after the next one, and those somebody has booked for others.
class LaterTrips extends ConsumerWidget {
  const LaterTrips({required this.trips, super.key});

  final List<Trip> trips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(trips.any((trip) => trip.bookerGoes) ? 'Also booked' : 'Booked for others'),
        for (final trip in trips)
          TrekLine(
            trek: trip.trek,
            detail: '${Format.day(trip.batch.start)}, ${_when(trip, today)}, ${_who(trip.booking)}',
            trailing: Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint, size: 22),
            onTap: () => context.push(Routes.pass(trip.booking.id)),
          ),
      ],
    );
  }

  static String _when(Trip trip, DateTime today) => switch (trip.daysToGo(today)) {
    <= 0 => 'on the trail now',
    1 => 'tomorrow',
    final days => 'in ${Format.days(days)}',
  };

  static String _who(Booking booking) {
    if (booking.bookerGoes) return Format.plural(booking.heads, 'seat');
    final first = booking.people.first.name.trim().split(' ').first;
    return booking.heads == 1 ? 'for $first' : 'for $first and ${booking.heads - 1} more';
  }
}

/// The booked trek is closed or restricted right now, or there is danger of
/// avalanches on it. Comes before any advice on getting ready for it.
class TripAccess extends StatelessWidget {
  const TripAccess(this.trek, {super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: Panel(child: AccessNote(trek)),
  );
}
