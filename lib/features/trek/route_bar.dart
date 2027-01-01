import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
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
    final look = accessLook(trek);
    final tone = look.tone.of(c);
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
                padding: Space.pageOf(context).copyWith(top: 8, bottom: 10),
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
                    padding: Space.pageOf(context).copyWith(top: 9, bottom: 9),
                    child: Row(
                      children: [
                        Icon(look.icon, size: 18, color: tone.$2),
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
    padding: Space.pageOf(context),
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
    // By night the page is as dark as the land under the chip, so what is on
    // turns light there, like any other picked chip.
    final ground = !isOn
        ? c.sunken
        : c.night
        ? c.ink
        : c.surface;
    final ink = !isOn
        ? c.inkSoft
        : c.night
        ? c.surface
        : c.ink;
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
              color: ground,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: isOn ? ground : c.line),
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

/// A line round a round button, which at night is as dark as the land it lies
/// on.
class Edged extends StatelessWidget {
  const Edged({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.night ? c.inkFaint : c.line),
      ),
      child: child,
    );
  }
}

/// For a trek whose organiser has listed no places.
class NoRoute extends StatelessWidget {
  const NoRoute({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Route map',
    children: [
      EmptyState(
        title: 'No route yet',
        message:
            'The organiser has not listed the places along the way, so there is no map to draw.',
        action: 'See the trek',
        onAction: () => context.canPop() ? context.pop() : context.go(Routes.trek(trek.id)),
      ),
    ],
  );
}
