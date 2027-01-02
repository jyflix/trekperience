import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/scenery/diorama.dart';
import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/scenery/scene_spec.dart';
import '../core/theme/space.dart';

/// Which card of a trek, if any, is opening into its page.
///
/// The same trek can be on screen several times, and a hero must be unique, so
/// only the card that was actually tapped gets to fly. It keeps that name when
/// the card of another trek is tapped while it is still in the air: Flutter does
/// not find a flight again whose hero has changed its tag.
abstract final class SceneFlight {
  static final _owners = ValueNotifier<Map<String, Object>>(const {});

  static void claim(String trekId, Object card) => _owners.value = {..._owners.value, trekId: card};
}

/// Carries a trek's scene between the arch on a card and the top of its page.
/// The arch opens out into the full width on the way.
class SceneHero extends StatelessWidget {
  /// On a card. [card] identifies it; call [SceneFlight.claim] with it just
  /// before navigating.
  const SceneHero.card({
    required this.trekId,
    required this.scene,
    required Object this.card,
    required this.child,
    this.shift,
    super.key,
  }) : seen = 1;

  /// On the trek's own page.
  const SceneHero.page({
    required this.trekId,
    required this.scene,
    required this.child,
    this.seen = 1,
    super.key,
  }) : card = null,
       shift = null;

  final String trekId;
  final SceneSpec scene;
  final Object? card;

  /// How much of the scene shows, from the top down. The rest lies under the
  /// page that was scrolled over it, and a flight must not uncover it. At 0
  /// there is nothing to fly from.
  final double seen;

  /// How far the land on the card has slid, so that it sets off from there.
  final ValueListenable<Offset>? shift;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: seen > 0 && !Motion.reduced(context),
    child: ValueListenableBuilder(
      valueListenable: SceneFlight._owners,
      builder: (context, owners, child) => Hero(
        tag: card == null || card == owners[trekId] ? 'scene-$trekId' : card!,
        flightShuttleBuilder: _shuttle,
        child: child!,
      ),
      child: child,
    ),
  );

  Widget _shuttle(
    BuildContext _,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final pushing = direction == HeroFlightDirection.push;
    final pageEnd = pushing ? to : from, cardEnd = pushing ? from : to;
    final page = _sizeOf(pageEnd) ?? const Size(390, 400);
    final seen = pageEnd.findAncestorWidgetOfExactType<SceneHero>()?.seen ?? 1;
    final cardSize = _sizeOf(cardEnd) ?? const Size(220, 200);
    final shift = cardEnd.findAncestorWidgetOfExactType<SceneHero>()?.shift;
    // Built once at each end's real size and then only scaled, so no frame of
    // the flight has to lay out new mountains.
    final wide = SizedBox.fromSize(
      size: page,
      child: Diorama(scene: scene),
    );
    final small = SizedBox.fromSize(
      size: cardSize,
      child: Diorama(scene: scene, shift: shift),
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = Motion.cross.transform(clamp01(animation.value));
        return LayoutBuilder(
          builder: (context, box) => ClipPath(
            clipper: _Flying(rise: lerp(box.maxWidth / 2, 0, t), seen: lerp(1, seen, t)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FittedBox(fit: BoxFit.cover, child: wide),
                if (t < .3)
                  Opacity(
                    opacity: clamp01(1 - t / .3),
                    child: FittedBox(fit: BoxFit.cover, child: small),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Both ends were laid out before the flight began. `context.size` refuses to
  /// say so while a frame is being built, which is when a flight starts.
  static Size? _sizeOf(BuildContext context) => switch (context.findRenderObject()) {
    final RenderBox box when box.hasSize => box.size,
    _ => null,
  };
}

/// The arch on its way between a card and a page, without what was hidden.
class _Flying extends CustomClipper<Path> {
  const _Flying({required this.rise, required this.seen});

  final double rise, seen;

  @override
  Path getClip(Size size) => StoneBorder(
    foot: 0,
    rise: rise,
  ).getOuterPath(Rect.fromLTWH(0, 0, size.width, size.height * seen));

  @override
  bool shouldReclip(_Flying old) => old.rise != rise || old.seen != seen;
}
