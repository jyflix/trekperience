import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/access_note.dart';
import '../../common/reach_tiles.dart';
import '../../common/tell_home.dart';
import '../../common/trek_picker.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/simulated_walk.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/users.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/domain.dart';
import 'gps_note.dart';
import 'keep_recording.dart';
import 'sos_button.dart';
import 'start_sheet.dart';
import 'trail_plan.dart';

/// The trail tab before a walk: what could be walked today, two ways to begin,
/// and the things people reach for outdoors.
class BeforeWalk extends ConsumerStatefulWidget {
  const BeforeWalk({super.key});

  @override
  ConsumerState<BeforeWalk> createState() => _BeforeWalkState();
}

class _BeforeWalkState extends ConsumerState<BeforeWalk> {
  /// Waiting for the phone to answer whether the GPS may be used.
  bool _asking = false;

  Future<void> _pick() async {
    final trek = await pickTrek(context, title: 'Which trek?');
    if (trek == null || !mounted) return;
    _choose(trek.id);
  }

  /// Null for their own trip.
  void _choose(String? trekId) {
    ref.read(liveTrekProvider.notifier).dismissTrouble();
    ref.read(chosenTrekProvider.notifier).choose(trekId);
  }

  Future<void> _track(TrailOffer offer) async {
    final from = await askStart(context, offer);
    if (from == null || !mounted) return;
    await _start(offer.trek, startKm: from);
  }

  Future<void> _start(Trek trek, {bool simulated = false, double startKm = 0}) async {
    if (_asking) return;
    setState(() => _asking = !simulated);
    try {
      final on = await ref
          .read(liveTrekProvider.notifier)
          .start(trek.id, simulated: simulated, startKm: startKm);
      if (on) Haptics.land();
    } on StoreRefusal catch (refusal) {
      if (mounted) showToast(context, refusal.message, icon: Icons.info_outline_rounded);
    } on PermissionDenied {
      if (mounted) showToast(context, 'Finish signing up as a member to track a walk.');
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final offer = ref.watch(trailOfferProvider);
    final now = ref.watch(clockProvider)();
    final hour = now.hour + now.minute / 60;
    return TabPage(
      header: SceneHeader(
        scene: offer?.trek.scene ?? EmptyState.quiet,
        hour: hour,
        moonPhase: moonPhaseAt(now),
        height: 262,
        trekker: offer == null ? null : .07,
        kicker: offer == null
            ? null
            : Text(offer.trek.devanagari, style: Type.hindi(15, weight: 620)),
        title: offer?.trek.name ?? 'Where to today?',
        detail: offer == null ? null : _whose(offer),
        actions: const [SosButton()],
        foot: offer == null
            ? null
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _OnScene(label: 'Another trek', icon: Icons.swap_horiz_rounded, onTap: _pick),
                  if (ref.watch(ownOfferProvider) case final own? when own.trek.id != offer.trek.id)
                    _OnScene(
                      label: 'Back to your trek',
                      icon: Icons.undo_rounded,
                      onTap: () => _choose(null),
                    ),
                ],
              ),
      ),
      children: [
        const SizedBox(height: 10),
        const OpenSosLine(),
        if (offer == null) ..._nothingPlanned() else ..._planned(offer),
        ReachTiles(trekId: offer?.trek.id, over: offer?.trek.name),
      ],
    );
  }

  String _whose(TrailOffer offer) {
    if (offer.dayNumber case final day?) return 'Day $day of ${offer.batch!.days}, today';
    return switch (offer.daysToGo) {
      null => Format.days(offer.trek.days),
      1 => 'Your trek starts tomorrow',
      final days => 'Your next trek, in $days days',
    };
  }

  List<Widget> _nothingPlanned() => [
    Text(
      'Pick a trek. Track it with GPS while you walk, or play it through on this screen first.',
      style: Type.body.soft(context),
    ),
    const SizedBox(height: 18),
    WayToWalk(
      title: 'Pick a trek',
      detail: 'Yours will turn up here by itself once you have booked one.',
      icon: Icons.terrain_rounded,
      main: true,
      onTap: _pick,
    ),
    const SizedBox(height: 24),
  ];

  List<Widget> _planned(TrailOffer offer) {
    final trek = offer.trek;
    final live = ref.watch(
      liveTrekProvider.select((l) => (on: l.isOn, by: l.userId, trouble: l.trouble)),
    );
    final other = live.on ? ref.watch(userByIdProvider(live.by ?? '')) : null;

    // On the day, the real walk comes first. Until then, and while a trek is
    // closed or asks for somebody's leave, the one on the sofa does.
    final isToday = !trek.isClosed && !offer.isAhead;
    final gpsFirst = isToday && !offer.needsLeave;
    final gps = WayToWalk(
      title: 'Track with GPS',
      detail: trek.isClosed
          ? 'Only once it has opened again.'
          : offer.needsLeave
          ? 'This trek is restricted. Ask first whether you may go.'
          : 'Records your real walk. Needs no network.',
      icon: Icons.near_me_rounded,
      main: gpsFirst,
      busy: _asking,
      onTap: () => _track(offer),
    );
    final here = WayToWalk(
      title: 'Walk it here',
      detail:
          'Simulated: ${trek.days == 1 ? 'the whole day' : '${trek.days} days'} in about '
          '${_about(SimulatedWalk(trek).length)}. Earns nothing, shows everything.',
      icon: Icons.play_arrow_rounded,
      main: !gpsFirst,
      onTap: () => _start(trek, simulated: true),
    );

    return [
      AccessNote(trek),
      const SizedBox(height: 14),
      if (offer.today case final today?) ...[
        _Today(day: today, trek: trek),
        const SizedBox(height: 18),
      ],
      if (other != null)
        Panel(
          child: Text(
            '${other.firstName} has a walk going on this phone. It has to be finished before '
            'another can start.',
            style: Type.body.ink(context),
          ),
        )
      else if (live.trouble case final trouble?)
        GpsNote(
          trouble: trouble,
          onRetry: _asking ? null : () => _track(offer),
          onSimulate: () => _start(trek, simulated: true),
        )
      else ...[
        gpsFirst ? gps : here,
        const SizedBox(height: 10),
        gpsFirst ? here : gps,
        if (isToday) ...[
          const KeepRecording(),
          const SizedBox(height: 6),
          TellHomeRow(trek, batch: offer.batch),
        ],
      ],
      const SizedBox(height: 14),
    ];
  }

  static String _about(Duration length) => '${(length.inSeconds / 5).round() * 5} seconds';
}

/// A button that sits in the scene it would change.
class _OnScene extends StatelessWidget {
  const _OnScene({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    depth: .05,
    focusRadius: BorderRadius.circular(23),
    child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.fromLTRB(13, 8, 17, 8),
      decoration: BoxDecoration(
        color: const Color(0x8C101B24),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21, color: Colors.white),
          const SizedBox(width: 8),
          Flexible(
            child: Text(label, style: Type.label.copyWith(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
}

/// One way to begin: a button that explains itself, big enough for gloves.
class WayToWalk extends StatelessWidget {
  const WayToWalk({
    required this.title,
    required this.detail,
    required this.icon,
    required this.onTap,
    this.main = false,
    this.busy = false,
    super.key,
  });

  final String title;
  final String detail;
  final IconData icon;
  final VoidCallback onTap;

  /// The one in the action colour.
  final bool main;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ink = main ? c.onSun : c.ink;
    return Pressable(
      onTap: busy ? null : onTap,
      depth: .022,
      label: '$title. $detail',
      focusRadius: Corners.cardAll,
      child: Container(
        constraints: const BoxConstraints(minHeight: 84),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        decoration: BoxDecoration(color: main ? c.sun : c.surface, borderRadius: Corners.cardAll),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Type.title.tint(ink)),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: Type.small.tint(main ? ink.withValues(alpha: .82) : c.inkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            SizedBox.square(
              dimension: 34,
              child: busy
                  ? Padding(
                      padding: const EdgeInsets.all(5),
                      child: CircularProgressIndicator(strokeWidth: 2.6, color: ink),
                    )
                  : Icon(icon, size: 34, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Today's stage of the itinerary, in one breath.
class _Today extends ConsumerWidget {
  const _Today({required this.day, required this.trek});

  final TrekDay day;
  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Format.duration(Duration(minutes: (day.hours * 60).round()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Today: ${day.title}', style: Type.heading.ink(context)),
        const SizedBox(height: 3),
        Text(
          day.km <= 0
              ? 'Nothing to walk. ${day.hours > 0 ? 'About $hours on the road.' : ''}'.trim()
              : '${Format.km(day.km)}, about $hours on foot, ending at ${ref.altitude(day.toM)}.',
          style: Type.body.soft(context),
        ),
      ],
    );
  }
}
