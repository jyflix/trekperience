import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../domain/models/trek.dart';
import 'access_panel.dart';
import 'route_marks.dart';

/// The name, and what the map is not for. It never scrolls away.
class RouteHeader extends StatelessWidget {
  const RouteHeader({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final blocked = trek.access == Access.closed || trek.access == Access.restricted;
    final tone = (trek.isClosed ? Tone.danger : Tone.warn).of(c);
    return ColoredBox(
      color: c.ground,
      child: SafeArea(
        bottom: false,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.gutter, 8, Space.gutter, 10),
                child: Row(
                  children: [
                    if (Navigator.of(context).canPop()) ...[
                      RoundAction(
                        icon: Icons.arrow_back_rounded,
                        label: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              trek.name,
                              style: Type.title.ink(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'A sketch for planning. Do not navigate with it.',
                            style: Type.small.soft(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (blocked)
                ColoredBox(
                  color: tone.$1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.gutter, vertical: 9),
                    child: Row(
                      children: [
                        Icon(iconOf(trek.access), size: 18, color: tone.$2),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(accessInShort(trek), style: Type.smallStrong.tint(tone.$2)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What can be taken off the map.
class LayerChips extends StatelessWidget {
  const LayerChips({required this.layers, required this.isOn, required this.onTap, super.key});

  final List<RouteLayer> layers;
  final bool Function(RouteLayer layer) isOn;
  final ValueChanged<RouteLayer> onTap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: Space.page,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Row(
        children: [
          for (final layer in layers) ...[
            if (layer != layers.first) const SizedBox(width: 8),
            _LayerChip(layer: layer, isOn: isOn(layer), onTap: () => onTap(layer)),
          ],
        ],
      ),
    ),
  );
}

/// Quieter than a filter, because all of them are on most of the time.
class _LayerChip extends StatelessWidget {
  const _LayerChip({required this.layer, required this.isOn, required this.onTap});

  final RouteLayer layer;
  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ink = isOn ? c.ink : c.inkSoft;
    return MergeSemantics(
      child: Semantics(
        toggled: isOn,
        child: Pressable(
          onTap: onTap,
          depth: .05,
          label: '${layer.label} on the map',
          focusRadius: BorderRadius.circular(22),
          child: AnimatedContainer(
            duration: Motion.base,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: isOn ? c.surface : c.sunken,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(isOn ? layer.icon : Icons.visibility_off_outlined, size: 17, color: ink),
                const SizedBox(width: 6),
                Text(
                  layer.label,
                  style: Type.smallStrong
                      .tint(ink)
                      .copyWith(decoration: isOn ? null : TextDecoration.lineThrough),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
