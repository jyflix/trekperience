import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/scene_header.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'photos.dart';
import 'ride.dart';

extension Pictured on Post {
  bool get hasPicture => scene != null || photo != null;
}

/// A post's picture as the feed shows it: the place and its name, running into
/// the card below through a ridge.
class PostPicture extends ConsumerWidget {
  const PostPicture({
    required this.scene,
    required this.photo,
    required this.trekId,
    this.hour,
    this.alive = false,
    this.seed = 7,
    super.key,
  });

  PostPicture.of(Post post, {super.key})
    : scene = post.scene,
      photo = post.photo,
      trekId = post.trekId,
      hour = null,
      alive = false,
      seed = post.id.hashCode % 23;

  final SceneSpec? scene;
  final String? photo;
  final String? trekId;

  /// Overrides the scene's own, while someone is still choosing.
  final double? hour;
  final bool alive;

  /// Shapes the ridge.
  final int seed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = trekId == null ? null : ref.watch(trekByIdProvider(trekId!));
    final white = switch (scene) {
      final scene? => Light.at(hour ?? scene.hour, scene.air).wantsWhiteText,
      null => true,
    };
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final wash = white ? const Color(0xFF06182A) : Colors.white;
    return Stack(
      fit: StackFit.expand,
      children: [
        scene == null ? PhotoFile(photo!) : Diorama(scene: scene!, hour: hour, alive: alive),
        if (trek != null) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.1,
                colors: [wash.withValues(alpha: .46), wash.withValues(alpha: 0)],
              ),
            ),
          ),
          Positioned(
            left: 18,
            top: 15,
            right: 18,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trek.devanagari,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Type.hindi(14, weight: 600).copyWith(color: ink),
                  ),
                  Text(
                    trek.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Type.title.copyWith(color: ink, fontSize: 22),
                  ),
                ],
              ),
            ),
          ),
        ],
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          height: RidgeEdge.height,
          child: RidgeEdge(color: context.palette.surface, seed: seed),
        ),
      ],
    );
  }
}

/// Carries a post's picture, or the ride of a plan, between its card and the
/// top of its own page.
class PictureFlight extends StatelessWidget {
  const PictureFlight({required this.post, required this.child, super.key});

  final Post post;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !Motion.reduced(context),
    child: Hero(tag: 'post-${post.id}', flightShuttleBuilder: _shuttle, child: child),
  );

  Widget _shuttle(
    BuildContext _,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final page = direction == HeroFlightDirection.push ? to : from;
    // Laid out once at the size of the page and scaled from there, so that no
    // frame of the flight has to raise new mountains.
    final size = switch (page.findRenderObject()) {
      final RenderBox box when box.hasSize => box.size,
      _ => const Size(390, 380),
    };
    final picture = SizedBox.fromSize(
      size: size,
      child: switch (post) {
        Post(buddy: _?) => PlanRide(post),
        Post(:final scene?) => Diorama(scene: scene),
        _ => PhotoFile(post.photo!),
      },
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => ClipRRect(
        borderRadius: BorderRadius.circular(
          lerp(Corners.card, 0, Motion.cross.transform(clamp01(animation.value))),
        ),
        child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: picture),
      ),
    );
  }
}
