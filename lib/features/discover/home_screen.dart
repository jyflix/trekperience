import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/announcement_banner.dart';
import '../../common/help_button.dart';
import '../../common/paused_note.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/space.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/journal.dart';
import '../../data/store/notices.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../data/weather/sun_times.dart';
import '../../data/weather/weather_provider.dart';
import '../../domain/domain.dart';
import 'home_find.dart';
import 'home_header.dart';
import 'home_plan.dart';
import 'home_prepare.dart';
import 'home_sections.dart';
import 'home_today.dart';

/// The member's home: the trip ahead and what is left to do for it, the walk
/// of the day for someone who is out, or somewhere to go.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(nextTripProvider);
    final today = ref.watch(todayProvider);
    final out = trip != null && isOnTrail(trip, today);
    final dayNumber = out ? trip.batch.dayNumberOn(today) ?? 1 : 0;
    final day = out ? plannedDay(trip, dayNumber) : null;
    final states = trip == null || out ? const <PrepState>[] : prepOf(ref, trip);
    final news = ref.watch(activeAnnouncementsProvider);
    bool urgent(Announcement a) => a.level == AdvisoryLevel.alert;

    final later = [
      for (final other in ref.watch(myTripsProvider))
        if (other.booking.id != trip?.booking.id && other.isAhead(today)) other,
    ];

    final last = ref.watch(myLogsProvider).firstOrNull;
    final lastTrek = last == null ? null : ref.watch(trekByIdProvider(last.trekId));
    final back = lastTrek != null && isJustBack(last!, lastTrek.days, today);

    final parts = <Widget>[
      if (ref.watch(currentUserProvider)?.suspended ?? false) const _Inset(child: PausedNote()),
      for (final part in homeParts(trip, today, back: back))
        ...switch (part) {
          HomePart.alerts => [for (final a in news.where(urgent)) _Inset(child: _Notice(a))],
          HomePart.notices => [
            for (final a in news.where((a) => !urgent(a))) _Inset(child: _Notice(a)),
          ],
          HomePart.access => [_Inset(child: TripAccess(trip!.trek))],
          HomePart.today => [
            _Inset(
              child: TodayOnTrail(trip: trip!, day: day),
            ),
          ],
          HomePart.prepare => [
            _Inset(
              child: BeforeYouGo(trip: trip!, states: states),
            ),
          ],
          HomePart.back => [
            _Inset(
              child: JustBack(log: last!, trek: lastTrek!),
            ),
          ],
          HomePart.find => const [_Inset(child: FindATrek())],
          HomePart.later => [if (later.isNotEmpty) _Inset(child: LaterTrips(trips: later))],
          HomePart.reports => [
            _Inset(
              child: FreshReports(about: trip?.trek.id, only: out),
            ),
          ],
          HomePart.season => [InSeasonRail(except: trip?.trek.id)],
          HomePart.story => [CampfireStory(about: trip?.trek.id)],
          HomePart.weekend => const [_Inset(child: WeekendRow())],
          HomePart.dial => const [_Inset(child: DialRow())],
        },
    ];
    // Built once, not with every step of the party in the header.
    final slivers = [for (final part in Ascend.all(parts)) SliverToBoxAdapter(child: part)];

    return PartyWalk(
      to: switch (trip) {
        null => null,
        final t when out => (dayNumber - .5) / t.batch.days,
        _ => .06 + .88 * readyShare(states),
      },
      builder: (context, at) => TabPage(
        header: _header(context, ref, trip: trip, out: out, day: day, at: at),
        onRefresh: () => _refresh(ref, trip),
        slivers: slivers,
      ),
    );
  }

  Widget _header(
    BuildContext context,
    WidgetRef ref, {
    required Trip? trip,
    required bool out,
    required TrekDay? day,
    required double? at,
  }) {
    final me = ref.watch(currentUserProvider);
    final now = ref.watch(clockProvider)();
    final today = ref.watch(todayProvider);
    final leader = trip?.batch.leaderId == null
        ? null
        : ref.watch(userByIdProvider(trip!.batch.leaderId!));
    final sun = switch (trip?.trek.high) {
      null => null,
      final high => SunTimes.at(high.lat, high.lng, now),
    };
    final inSeason = ref.watch(inSeasonNowProvider).length;
    // Large type wraps, and must not run into what stands in the scene.
    final larger = MediaQuery.textScalerOf(context).scale(16) / 16 - 1;
    return SceneHeader(
      scene: trip?.trek.scene ?? Role.member.scene,
      hour: sun == null
          ? now.hour + now.minute / 60
          : sceneHour(now, sunrise: sun.sunrise, sunset: sun.sunset),
      moonPhase: moonPhaseAt(now),
      height: trip == null ? 268 : 336 + math.max(0, larger) * 110,
      trekker: at,
      kicker: SnugText('${Format.greeting(now)}, ${me?.firstName ?? 'there'}', lines: 2),
      title: homeTitle(trip, today),
      detail: switch (trip) {
        null => '${Format.plural(inSeason, 'trek')} at their best in ${Format.month(now.month)}',
        _ when out => day?.title ?? trip.trek.name,
        _ when leader != null => '${Format.days(trip.batch.days)} with ${leader.name}',
        _ => '${Format.days(trip.batch.days)}, no leader named yet',
      },
      foot: switch (trip) {
        null => null,
        _ when out && day != null && day.day < trip.batch.days => HeaderFoot(
          trip: trip,
          stone: TonightStone(trip: trip, day: day),
        ),
        _ when out => HeaderFoot(trip: trip, stone: const SizedBox.shrink()),
        _ => HeaderFoot(trip: trip, stone: MeetingStone(trip)),
      },
      actions: [
        const HelpButton(),
        RoundAction(
          icon: Icons.notifications_none_rounded,
          label: 'Notifications',
          badge: ref.watch(unreadCountProvider),
          onScene: true,
          onPressed: () => context.push(Routes.notifications),
        ),
      ],
    );
  }

  Future<void> _refresh(WidgetRef ref, Trip? trip) async {
    ref.invalidate(clockProvider);
    if (trip == null) return;
    final weather = weatherProvider(trip.trek.id);
    ref.invalidate(weather);
    await ref.read(weather.future);
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: Space.pageOf(context), child: child);
}

class _Notice extends StatelessWidget {
  const _Notice(this.announcement);

  final Announcement announcement;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: AnnouncementCard(announcement, key: ValueKey(announcement.id)),
  );
}
