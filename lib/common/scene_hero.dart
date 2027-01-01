import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/scenery/diorama.dart';
import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/scenery/scene_spec.dart';
import '../core/theme/space.dart';

/// Which card, if any, is opening into its page.
///
/// The same trek can be on screen several times, and a hero must be unique, so
/// only the card that was actually tapped gets to fly.
abstract final class SceneFlight {
  static final owner = ValueNotifier<Object?>(null);
}

/// Carries a trek's scene between the arch on a card and the top of its page.
/// The arch opens out into the full width on the way.
class SceneHero extends StatelessWidget {
  /// On a card. [card] identifies it; call `SceneFlight.owner.value = card`
  /// just before navigating.
  const SceneHero.card({
    required this.trekId,
    required this.scene,
    required Object this.card,
    required this.child,
    super.key,
  });

  /// On the trek's own page.
  const SceneHero.page({required this.trekId, required this.scene, required this.child, super.key})
    : card = null;

  final String trekId;
  final SceneSpec scene;
  final Object? card;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !Motion.reduced(context),
    child: ValueListenableBuilder(
      valueListenable: SceneFlight.owner,
      builder: (context, owner, child) => Hero(
        tag: card == null || card == owner ? 'scene-$trekId' : card!,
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
    final page = _sizeOf(pushing ? to : from) ?? const Size(390, 400);
    final cardSize = _sizeOf(pushing ? from : to) ?? const Size(220, 200);
    // Built once at each end's real size and then only scaled, so no frame of
    // the flight has to lay out new mountains.
    final wide = SizedBox.fromSize(
      size: page,
      child: Diorama(scene: scene),
    );
    final small = SizedBox.fromSize(
      size: cardSize,
      child: Diorama(scene: scene),
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = Motion.cross.transform(clamp01(animation.value));
        return LayoutBuilder(
          builder: (context, box) => ClipPath(
            clipper: ShapeBorderClipper(
              shape: StoneBorder(foot: 0, rise: lerp(box.maxWidth / 2, 0, t)),
            ),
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
