import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../domain/dates.dart';
import 'night_strip.dart';
import 'sky_motion.dart';

const _pale = Color(0xFFB9C6D8);

/// The way back, and whose sky this is.
class SkyHeader extends StatelessWidget {
  const SkyHeader({required this.place, required this.detail, required this.onPlace, super.key});

  final String place;
  final String detail;
  final VoidCallback onPlace;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        if (Navigator.of(context).canPop()) ...[
          RoundAction(
            icon: Icons.arrow_back_rounded,
            label: 'Back',
            onScene: true,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 10),
        ] else
          const SizedBox(width: 8),
        Expanded(
          child: Pressable(
            onTap: onPlace,
            label: 'Night sky over $place, $detail. Change the place',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Night sky, $place',
                          style: Type.heading.copyWith(color: Colors.white, height: 1.15),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.expand_more_rounded, size: 20, color: _pale),
                    ],
                  ),
                  Text(
                    detail,
                    style: Type.small.copyWith(color: _pale),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The time, the two round buttons and the night itself.
class SkyDock extends StatelessWidget {
  const SkyDock({
    required this.motion,
    required this.live,
    required this.tonight,
    required this.begun,
    required this.following,
    required this.onScrub,
    required this.onPresent,
    required this.onList,
    required this.onFollow,
    this.short = false,
    super.key,
  });

  final SkyMotion motion;
  final bool live;

  /// The evening of the night that is under way, or of the next one.
  final DateTime tonight;

  /// Whether that night has begun, so that there is a "now" to go back to.
  final bool begun;
  final bool following;
  final VoidCallback onScrub;
  final VoidCallback onPresent;
  final VoidCallback onList;
  final VoidCallback onFollow;

  /// Only the strip: on a small phone a card needs the rest of the room.
  final bool short;

  @override
  Widget build(BuildContext context) => Container(
    // Looking high up there is no ground left for the words to lie on.
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x0004070E), Color(0xB304070E), Color(0xE604070E)],
        stops: [0, .3, 1],
      ),
    ),
    padding: EdgeInsets.fromLTRB(
      Space.gutter - 5,
      14,
      Space.gutter - 5,
      math.max(12, MediaQuery.paddingOf(context).bottom + 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!short) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: ListenableBuilder(
              listenable: motion,
              builder: (context, buttons) => Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                runSpacing: 8,
                children: [
                  _time(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_away) ...[_now(context), const SizedBox(width: 10)],
                      buttons!,
                    ],
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RoundAction(
                    icon: Icons.format_list_bulleted_rounded,
                    label: 'What is up',
                    onPressed: onList,
                    size: 50,
                  ),
                  const SizedBox(width: 10),
                  RoundAction(
                    icon: following
                        ? Icons.screen_rotation_rounded
                        : Icons.screen_rotation_outlined,
                    label: following ? 'Stop following the phone' : 'Point the phone at the sky',
                    active: following,
                    onPressed: onFollow,
                    size: 50,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        NightStrip(motion: motion, onScrub: onScrub),
      ],
    ),
  );

  bool get _thisNight => motion.night.sunset.isSameDay(tonight);

  /// Whether there is somewhere to go back to.
  bool get _away {
    if (live) return false;
    return !_thisNight || begun || motion.goal.difference(motion.night.opening).inMinutes.abs() > 2;
  }

  Widget _time() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(_day, style: Type.smallStrong.copyWith(color: _pale)),
      Text(Format.time(motion.goal), style: Type.figure(34).copyWith(color: Colors.white)),
    ],
  );

  String get _day {
    if (live) return 'Now';
    final goal = motion.goal, evening = motion.night.sunset;
    if (!_thisNight) return Format.day(goal);
    return goal.isSameDay(evening) ? 'Tonight' : 'Early ${Format.day(goal)}';
  }

  Widget _now(BuildContext context) => Pressable(
    onTap: onPresent,
    label: begun ? 'Back to now' : 'Back to tonight, when it is dark',
    child: Container(
      constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: ShapeDecoration(color: context.palette.sunken, shape: const StadiumBorder()),
      child: Text(begun ? 'Now' : 'Tonight', style: Type.smallStrong.copyWith(color: Colors.white)),
    ),
  );
}

/// A line of help over the sky.
class SkyHint extends StatelessWidget {
  const SkyHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 20),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: const BoxDecoration(color: Color(0xCC101B24), borderRadius: Corners.controlAll),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: Type.small.copyWith(color: Colors.white)),
    ),
  );
}
