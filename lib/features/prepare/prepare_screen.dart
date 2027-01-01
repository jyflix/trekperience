import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/reminder_row.dart';
import '../../common/tell_home.dart';
import '../../common/trek_picker.dart';
import '../../common/trek_stone.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'permit_rows.dart';
import 'prep_lane.dart';
import 'prep_road.dart';
import 'prep_words.dart';
import 'road_end.dart';

/// The weeks before a trek, as a road down the page: the walker stands on
/// today, every stretch has one thing to get done, and the mountain is at the
/// end of it.
class PrepareScreen extends ConsumerWidget {
  const PrepareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(prepStateProvider)) {
    final state? => _Road(state),
    null => const _PickOne(),
  };
}

class _Road extends ConsumerWidget {
  const _Road(this.state);

  final PrepState state;

  Future<void> _change(BuildContext context, WidgetRef ref) async {
    final today = ref.read(todayProvider);
    final trips = [
      for (final trip in ref.read(myTripsProvider))
        if (trip.isAhead(today)) trip,
    ];
    final picked = ref.read(pickedTrekProvider.notifier);
    final other = trips.isEmpty
        ? ''
        : await showTrailSheet<String>(
            context,
            title: 'Get ready for',
            builder: (context) => _Trips(trips: trips, today: today),
          );
    if (other == null) return;
    if (other.isNotEmpty) return picked.pick(other);
    if (!context.mounted) return;
    final trek = await pickTrek(context, title: 'Get ready for');
    if (trek != null) picked.pick(trek.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = state.trek, trip = state.trip;
    final warned =
        trek.access == Access.closed ||
        trek.access == Access.restricted ||
        avalancheAlert(trek, ref.watch(todayProvider).month);
    final words = PrepWords(state);
    void open(PrepPart part) => context.push(switch (part) {
      PrepPart.train => Routes.training,
      PrepPart.permits => Routes.permits(trek.id),
      PrepPart.pack => Routes.packing(trek.id),
      PrepPart.travel => trip == null ? Routes.trek(trek.id) : Routes.pass(trip.booking.id),
    });

    Widget part(PrepPart part, IconData icon, Animation<double> walked, {Widget? more}) {
      final (:title, :days, :state) = words.of(part);
      return RoadStretch(
        index: part.index,
        walked: walked,
        icon: icon,
        done: this.state.isDone(part),
        next: !this.state.isShut && this.state.next == part,
        dated: trip != null,
        onTap: more == null ? () => open(part) : null,
        label: more == null ? '$title. $days. $state' : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: Type.title.ink(context))),
                if (more == null)
                  Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint, size: 22),
              ],
            ),
            const SizedBox(height: 3),
            Text(days, style: Type.small.soft(context)),
            const SizedBox(height: 10),
            Text(state, style: Type.bodyStrong.ink(context)),
            ?more,
          ],
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                TrailBar(
                  title: words.title,
                  actions: [
                    RoundAction(
                      icon: Icons.swap_horiz_rounded,
                      label: 'Get ready for another trek',
                      onPressed: () => _change(context, ref),
                    ),
                  ],
                ),
                SliverPadding(
                  padding: Space.pageOf(context).copyWith(top: 4),
                  sliver: SliverList.list(
                    children: Ascend.all([
                      Semantics(
                        header: true,
                        child: Text(words.title, style: Type.hero.ink(context)),
                      ),
                      const SizedBox(height: 8),
                      Text(words.lede, style: Type.body.soft(context)),
                      if (warned) ...[
                        const SizedBox(height: 20),
                        AccessLine.of(trek),
                        const SizedBox(height: 10),
                        LongNote(trek.accessNote),
                      ],
                      const SizedBox(height: 24),
                    ]),
                  ),
                ),
                SliverPadding(
                  // The road runs in the margin.
                  padding: EdgeInsets.symmetric(horizontal: Space.sideOf(context) - Space.gutter),
                  sliver: SliverToBoxAdapter(
                    child: RoadWalk(
                      key: ValueKey(trek.id),
                      at: state.at,
                      builder: (context, walked) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          part(PrepPart.train, Icons.directions_run_rounded, walked),
                          part(PrepPart.permits, Icons.assignment_outlined, walked),
                          part(PrepPart.pack, Icons.backpack_outlined, walked),
                          part(
                            PrepPart.travel,
                            Icons.directions_bus_outlined,
                            walked,
                            more: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (trek.gettingThere.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  HeightText(trek.gettingThere, style: Type.small.soft(context)),
                                ],
                                const SizedBox(height: 8),
                                if (trip == null)
                                  TrailRow(
                                    icon: Icons.calendar_month_outlined,
                                    title: 'Pick a date',
                                    detail: 'The road fills with days once there is one.',
                                    onTap: () => context.push(Routes.trek(trek.id)),
                                  )
                                else ...[
                                  TellHomeRow(trek, batch: trip.batch),
                                  const ReminderRow(),
                                ],
                              ],
                            ),
                          ),
                          RoadEnd(
                            trek: trek,
                            detail: words.arrival,
                            onTap: () => context.push(Routes.trek(trek.id)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          BottomDock(
            child: SunButton(
              label: words.action,
              onPressed: () {
                if (state.isShut) {
                  context.push(Routes.trek(trek.id));
                } else if (state.isUnderWay) {
                  context.go(Routes.trail);
                } else {
                  open(state.next);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Trips that lie ahead, and a way to any other trek. Pops a trek's id, or ''
/// for another one.
class _Trips extends StatelessWidget {
  const _Trips({required this.trips, required this.today});

  final List<Trip> trips;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final trip in trips)
        TrekLine(
          trek: trip.trek,
          detail: trip.daysToGo(today) > 0
              ? '${Format.day(trip.batch.start)}, in ${Format.days(trip.daysToGo(today))}'
              : 'Under way',
          onTap: () => Navigator.of(context).pop(trip.trek.id),
        ),
      TrailRow(
        icon: Icons.search_rounded,
        title: 'Another trek',
        detail: 'To see what it takes before you book.',
        onTap: () => Navigator.of(context).pop(''),
      ),
    ],
  );
}

/// Without a trip there is still something to prepare for: a wish.
class _PickOne extends ConsumerWidget {
  const _PickOne();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider).month;
    final saved = ref.watch(savedTreksProvider);
    final treks = ref.watch(liveTreksProvider);
    final mine = [
      for (final trek in treks)
        if (saved.contains(trek.id)) trek,
    ];
    final now = [
      for (final trek in treks)
        if (!mine.contains(trek) &&
            trek.isInSeason(month) &&
            trek.beginnerFriendly &&
            trek.access != Access.closed &&
            trek.access != Access.restricted)
          trek,
    ].take(4).toList();
    void pick(Trek trek) => ref.read(pickedTrekProvider.notifier).pick(trek.id);

    return TrailPage(
      title: 'What are you getting ready for?',
      lede: 'Pick a trek and see what it asks for: training, permits, packing and the way there.',
      bottom: SunButton(
        label: 'Look through all treks',
        onPressed: () async {
          final trek = await pickTrek(context, title: 'Get ready for');
          if (trek != null) pick(trek);
        },
      ),
      children: Ascend.all([
        if (mine.isNotEmpty) ...[
          const SectionTitle('Saved by you', padding: EdgeInsets.only(top: 6, bottom: 4)),
          for (final trek in mine) TrekLine(trek: trek, onTap: () => pick(trek)),
        ],
        if (now.isNotEmpty) ...[
          SectionTitle(
            'First treks for ${Format.month(month)}',
            padding: EdgeInsets.only(top: mine.isEmpty ? 6 : 26, bottom: 4),
          ),
          Text('Good for beginners with a guide.', style: Type.small.soft(context)),
          const SizedBox(height: 4),
          for (final trek in now) TrekLine(trek: trek, onTap: () => pick(trek)),
        ],
        const SectionTitle('Not sure yet', padding: EdgeInsets.only(top: 26, bottom: 4)),
        TrailRow(
          icon: Icons.directions_run_rounded,
          title: 'Start training',
          detail: 'Eight weeks that work for any trek.',
          onTap: () => context.push(Routes.training),
        ),
        TrailRow(
          icon: Icons.school_outlined,
          title: 'Learn the basics',
          detail: 'Eight short lessons, each with a quiz.',
          onTap: () => context.push(Routes.learn),
        ),
      ]),
    );
  }
}
