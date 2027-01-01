import 'package:material_ui/material_ui.dart';

import '../../common/announcement_banner.dart';
import '../../common/role_scene.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/scene_header.dart';
import '../../domain/domain.dart';

/// The top of somebody's home with a message on it, the way they will find it.
/// It opens and closes like the real one.
class HomeWindow extends StatelessWidget {
  const HomeWindow({required this.role, required this.announcement, super.key});

  final Role role;
  final Announcement announcement;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: Corners.cardAll,
        border: Border.all(color: c.line, width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: Corners.cardAll,
        child: ColoredBox(
          color: c.ground,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 118,
                child: ExcludeSemantics(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedSwitcher(
                        duration: Motion.settle,
                        transitionBuilder: plainFade,
                        child: Diorama(key: ValueKey(role), scene: role.scene, alive: false),
                      ),
                      const Align(alignment: Alignment.bottomCenter, child: RidgeEdge()),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                // An alert starts open, so the level decides which card it is.
                child: AnnouncementCard(announcement, key: ValueKey(announcement.level)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
