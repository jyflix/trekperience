import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';

/// Somebody's milestone, as they see it themselves.
///
/// A new role is brushed over the old one. While an account is paused the paint
/// is off, because then the role opens nothing.
class PersonStone extends StatelessWidget {
  const PersonStone(this.user, {this.width = 124, super.key});

  final AppUser user;
  final double width;

  @override
  Widget build(BuildContext context) {
    final off = user.suspended;
    final ink = off ? context.palette.ink : StonePaint.ink;
    return Semantics(
      image: true,
      label: '${user.role.label}${off ? ', suspended' : ''}',
      excludeSemantics: true,
      child: RoadStone(
        cap: user.role.cap,
        width: width,
        unpainted: off,
        seed: user.name.length,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              user.initials,
              textScaler: TextScaler.noScaling,
              style: Type.figure(width * .36, weight: 700).copyWith(color: ink),
            ),
            SizedBox(height: width * .04),
            AnimatedSwitcher(
              duration: Motion.settle,
              transitionBuilder: plainFade,
              child: Text(
                user.role.label,
                key: ValueKey(user.role),
                textScaler: TextScaler.noScaling,
                style: Type.smallStrong.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
