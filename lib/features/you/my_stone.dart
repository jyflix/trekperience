import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'stone_face.dart';

/// Somebody's milestone as it would look with this name, place and [role].
/// Another role is brushed on over the old one.
class MyStone extends StatelessWidget {
  const MyStone({
    required this.name,
    required this.city,
    required this.role,
    this.width = 138,
    super.key,
  });

  final String name;
  final String city;
  final Role role;
  final double width;

  @override
  Widget build(BuildContext context) => Center(
    child: ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: RoadStone(
          cap: role.cap,
          width: width,
          height: width * 1.19,
          onCap: AnimatedSwitcher(
            duration: Motion.settle,
            // The old word is gone before the new one comes.
            switchInCurve: const Interval(.5, 1),
            switchOutCurve: const Interval(.5, 1),
            transitionBuilder: plainFade,
            child: Text(
              role.label,
              key: ValueKey(role),
              style: Type.label.copyWith(color: role.onCap, fontSize: width * .1),
            ),
          ),
          child: SizedBox(
            width: StoneFace.roomOn(width),
            height: width * .55,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: StoneFace(name: name, city: city, room: StoneFace.roomOn(width)),
            ),
          ),
        ),
      ),
    ),
  );
}
