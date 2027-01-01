import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/space.dart';
import '../core/theme/type.dart';
import 'night_sky_tile.dart';

/// The things worth having under a thumb, walk or no walk. The same for everyone,
/// so that nobody has to look for a tool twice.
class ReachTiles extends StatelessWidget {
  const ReachTiles({this.trekId, this.over, super.key});

  /// The trek whose sky is shown, and its name.
  final String? trekId, over;

  static const _tiles = [
    ('Altitude check', Icons.monitor_heart_outlined, Routes.altitudeCheck),
    ('Lantern', Icons.flashlight_on_outlined, Routes.lantern),
    ('Compass', Icons.explore_outlined, Routes.compass),
    ('Helplines', Icons.call_outlined, Routes.helplines),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Four abreast, or two by two once the words need the room.
      const gap = 10.0;
      final letter = MediaQuery.textScalerOf(context).scale(13.5) / 13.5;
      final across = box.maxWidth / 4 - gap >= 72 * letter ? 4 : 2;
      final width = (box.maxWidth - gap * (across - 1)) / across;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (label, icon, path) in _tiles)
            SizedBox(
              width: math.max(0, width),
              child: _Tile(label: label, icon: icon, onTap: () => context.push(path)),
            ),
          NightSkyTile(over: over, onTap: () => context.push(Routes.sky(trekId))),
        ],
      );
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      label: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.fromLTRB(12, 13, 8, 11),
        decoration: BoxDecoration(color: c.surface, borderRadius: Corners.cardAll),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 27, color: c.ink),
            const SizedBox(height: 9),
            Text(label, style: Type.smallStrong.ink(context)),
          ],
        ),
      ),
    );
  }
}
