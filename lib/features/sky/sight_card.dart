import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../domain/sky/sights.dart';
import '../../domain/sky/turn.dart';
import '../../domain/sky/words.dart';
import 'sky_dock.dart';
import 'sky_map.dart';
import 'sky_motion.dart';

/// The space between the title and the time. The card of what is picked comes up
/// in it, or a line of help.
class CardStage extends StatelessWidget {
  const CardStage({
    required this.cardKey,
    required this.sight,
    required this.motion,
    required this.onClose,
    required this.hint,
    super.key,
  });

  /// Sits on the card, so that its height can be read.
  final Key cardKey;
  final Sight? sight;
  final SkyMotion motion;
  final VoidCallback onClose;
  final String? hint;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: sight == null,
    child: Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedSwitcher(
        duration: Motion.settle,
        reverseDuration: Motion.quick,
        switchInCurve: Motion.ascend,
        transitionBuilder: (child, t) => FadeTransition(
          opacity: t,
          child: Motion.reduced(context)
              ? child
              : SlideTransition(
                  position: Tween(begin: const Offset(0, .12), end: Offset.zero).animate(t),
                  child: child,
                ),
        ),
        child: switch ((sight, hint)) {
          (final sight?, _) => Padding(
            key: ValueKey(sight.id),
            // However long the story is, some sky is left to see it in.
            padding: const EdgeInsets.fromLTRB(12, 96, 12, 0),
            child: ConstrainedBox(
              key: cardKey,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .42,
                maxWidth: 520,
              ),
              child: SightCard(sight: sight, motion: motion, onClose: onClose),
            ),
          ),
          (null, final hint?) => SkyHint(key: ValueKey(hint), hint),
          _ => const SizedBox.shrink(),
        },
      ),
    ),
  );
}

/// What the picked light is, where it stands, and what is told about it.
class SightCard extends StatelessWidget {
  const SightCard({required this.sight, required this.motion, required this.onClose, super.key});

  final Sight sight;
  final SkyMotion motion;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
    color: context.palette.surface,
    borderRadius: Corners.cardAll,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Semantics(
                    header: true,
                    child: Wrap(
                      spacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        Text(sight.name, style: Type.title.ink(context)),
                        if (sight.devanagari.isNotEmpty)
                          Text(sight.devanagari, style: Type.hindi(17).soft(context)),
                      ],
                    ),
                  ),
                ),
              ),
              RoundAction(icon: Icons.close_rounded, label: 'Close', onPressed: onClose),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListenableBuilder(
                  listenable: motion,
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          if (sight.western.isNotEmpty) _capital(sight.western),
                          _place(),
                        ].join('. '),
                        style: Type.smallStrong.copyWith(color: context.palette.sunInk),
                      ),
                      _wayThere(context),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(sight.story, style: Type.body.ink(context)),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// While the sky follows the phone, this says where to turn it.
  Widget _wayThere(BuildContext context) {
    if (!motion.following) return const SizedBox.shrink();
    final way = skyGuide.wayTo(sight, motion.sky);
    final words = way.z < 0 ? null : turnWords(motion.ahead, way);
    if (words == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          // Behind one's back either way round is as good.
          Transform.rotate(
            angle: words.startsWith('Turn round') ? 0 : motion.bearingOf(way),
            child: Icon(
              words.startsWith('Turn round')
                  ? Icons.u_turn_right_rounded
                  : Icons.arrow_upward_rounded,
              color: context.palette.sun,
              size: 26,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text('$words.', style: Type.bodyStrong.ink(context))),
        ],
      ),
    );
  }

  String _place() {
    final sky = motion.sky;
    final way = skyGuide.wayTo(sight, sky);
    final where = whereWords(way);
    if (sight.id == Sights.moon.id && way.altitude > 0) {
      return '$where, ${(sky.lit * 100).round()} per cent lit';
    }
    // The height of Dhruva is the one worth measuring: it says how far north
    // one stands.
    if (sight.id == Sights.dhruva.id) {
      final fists = fistsUp(way.altitude);
      return '$where, ${fists == 1 ? 'one fist' : '$fists fists'} up at arm\'s length';
    }
    return where;
  }

  static String _capital(String text) => text[0].toUpperCase() + text.substring(1);
}
