import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/elevation_profile.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/position_source.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'daylight_arc.dart';
import 'gps_note.dart';
import 'sos_button.dart';
import 'trail_plan.dart';
import 'trail_scene.dart';
import 'walk_controls.dart';
import 'walk_figures.dart';

/// The trail tab during a walk, moving or paused.
class WalkingView extends ConsumerWidget {
  const WalkingView({required this.trek, required this.onFinish, super.key});

  final Trek trek;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(
      myLiveTrekProvider.select(
        (l) => (
          phase: l.phase,
          simulated: l.simulated,
          recovered: l.recovered,
          trouble: l.trouble,
          marks: l.marks,
        ),
      ),
    );
    final clock = ref.watch(clockProvider);
    final bars = ref.watch(
      myLiveTrekProvider.select((l) => sceneBars(trek.scene, hoursSinceStart(l, clock()) % 24)),
    );
    final below = MediaQuery.paddingOf(context).bottom;
    final arrived = live.phase == LivePhase.arrived;
    return ScreenLight(
      // A simulated walk is a minute of watching, longer than most phones wait
      // before they go dark. A real one is hours, and the battery matters more.
      enabled: live.simulated && live.phase == LivePhase.running,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: bars,
        child: Scaffold(
          body: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  WalkScene(trek: trek),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      Space.gutter,
                      12,
                      Space.gutter,
                      below + WalkControls.height + 32,
                    ),
                    sliver: SliverList.list(
                      children: [
                        const OpenSosLine(),
                        if (live.trouble case final trouble?) ...[
                          GpsNote(
                            trouble: trouble,
                            onRetry: trouble == GpsTrouble.weak
                                ? null
                                : () => ref.read(liveTrekProvider.notifier).resume(),
                          ),
                          const SizedBox(height: 18),
                        ],
                        _Standing(trek: trek, phase: live.phase, recovered: live.recovered),
                        const WalkFigures(),
                        if (!arrived) ...[
                          const SizedBox(height: 22),
                          WayAhead(trek: trek),
                          const SizedBox(height: 26),
                          DaylightCard(trek: trek),
                        ],
                        const SectionTitle('The way'),
                        _WalkProfile(trek: trek),
                        if (live.marks.isNotEmpty) ...[
                          const SectionTitle('Marked by you'),
                          _Marks(live.marks),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              // The page ends behind the plate, not in the gap under it.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: below + 8 + WalkControls.height / 2,
                child: ColoredBox(color: context.palette.ground),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: below + 8,
                child: WalkControls(onFinish: onFinish),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Why nothing is moving, when nothing is.
class _Standing extends ConsumerWidget {
  const _Standing({required this.trek, required this.phase, required this.recovered});

  final Trek trek;
  final LivePhase phase;
  final bool recovered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simulated = ref.watch(myLiveTrekProvider.select((l) => l.simulated));
    final km = ref.watch(myLiveTrekProvider.select((l) => l.km));
    final (String, String)? words = switch (phase) {
      LivePhase.paused when recovered => (
        'Your walk was still on',
        'The app was closed after ${Format.km(km)}. Nothing has been recorded since. Go on from '
            'here, or finish it.',
      ),
      LivePhase.paused => (
        'Paused',
        simulated ? 'The simulated walk waits for you.' : 'Time and distance stand still.',
      ),
      LivePhase.arrived => (
        'That was ${trek.name}',
        'The whole trek, simulated. Plant your flag to see its story.',
      ),
      LivePhase.running || LivePhase.idle => null,
    };
    if (words == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(words.$1, style: Type.title.ink(context)),
          const SizedBox(height: 3),
          Text(words.$2, style: Type.body.soft(context)),
        ],
      ),
    );
  }
}

/// The climb with the walker on it. Only the painter follows the walk.
class _WalkProfile extends ConsumerStatefulWidget {
  const _WalkProfile({required this.trek});

  final Trek trek;

  @override
  ConsumerState<_WalkProfile> createState() => _WalkProfileState();
}

class _WalkProfileState extends ConsumerState<_WalkProfile> {
  late final _share = ValueNotifier(_of(ref.read(myLiveTrekProvider)));
  late final List<ProfilePoint> _points = [
    for (final place in widget.trek.waypoints)
      (km: place.km, altitudeM: place.altitudeM.toDouble(), name: placeName(place)),
  ];

  double _of(LiveTrek live) => live.alongOf(widget.trek) / widget.trek.routeKm;

  @override
  void dispose() {
    _share.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(myLiveTrekProvider, (_, live) {
      if (live.isOn) _share.value = _of(live);
    });
    final ValueListenable<double> share = _share;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ElevationProfile(points: _points, progress: share, feet: ref.feet, height: 200),
        const SizedBox(height: 8),
        Text(
          'A sketch of the route, not a map. Your place on it comes from the distance walked.',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}

class _Marks extends ConsumerWidget {
  const _Marks(this.marks);

  final List<LiveMark> marks;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      for (final (i, mark) in marks.reversed.indexed) ...[
        if (i > 0) Divider(height: 1, color: context.palette.line),
        TrailRow(
          icon: Icons.push_pin_outlined,
          title: mark.label,
          detail: '${Format.km(mark.km)} along, ${ref.altitude(mark.altitudeM)}',
        ),
      ],
    ],
  );
}
