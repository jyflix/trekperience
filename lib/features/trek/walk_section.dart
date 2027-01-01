import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/space.dart';
import 'climb_strip.dart';
import 'day_entry.dart';
import 'walk_reader.dart';

/// The walk, day by day, with the climb pinned above it.
class WalkSection extends StatelessWidget {
  const WalkSection({required this.reader, required this.scene, super.key});

  final WalkReader reader;
  final SceneSpec scene;

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      PinnedHeaderSliver(
        child: SizedBox(
          height: reader.strip,
          child: ClimbStrip(reader: reader, scene: scene),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: Space.sideOf(context) - 12),
          child: Column(
            key: reader.list,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, day) in reader.plan.days.indexed) ...[
                if (i > 0) const DayGap(),
                DayEntry(
                  key: reader.days[i],
                  day: day,
                  index: i,
                  spot: reader.spot,
                  onTap: () => reader.goToDay(i, still: Motion.reduced(context)),
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}
