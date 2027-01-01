import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/rolling_number.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/domain.dart';
import 'packing_plan.dart';
import 'rucksack_layout.dart';
import 'rucksack_motion.dart';
import 'rucksack_painter.dart';

/// The rucksack in front of the country it is going to, with its weight. It
/// folds away as the list scrolls, but the bag never leaves: whatever is ticked
/// further down still has somewhere to land.
class PackingHeader extends StatelessWidget {
  const PackingHeader({
    required this.trek,
    required this.plan,
    required this.motion,
    required this.bagKey,
    required this.onDropped,
    this.carriedForYou = false,
    super.key,
  });

  final Trek trek;
  final PackPlan plan;
  final RucksackMotion motion;

  /// A mule or a porter takes the big bag, so this is not on anybody's back.
  final bool carriedForYou;

  /// Finds the drawing on screen, so that things know where to fly.
  final GlobalKey bagKey;

  /// Something was let go over the bag, at this spot on the screen.
  final void Function(PackItem item, Offset at) onDropped;

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.of(context);
    return SliverPersistentHeader(
      pinned: true,
      delegate: _Delegate(
        this,
        top: view.padding.top,
        open: (view.size.height * .46).clamp(280.0, 404.0),
        ground: context.palette.ground,
      ),
    );
  }
}

class _Delegate extends SliverPersistentHeaderDelegate {
  _Delegate(this.header, {required this.top, required this.open, required this.ground});

  final PackingHeader header;
  final double top, open;
  final Color ground;

  static const _shut = 138.0;

  @override
  double get maxExtent => top + open;

  @override
  double get minExtent => top + _shut;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    final trek = header.trek;
    final light = Light.at(trek.scene.hour, trek.scene.air);
    final white = light.wantsWhiteText;
    final night = const Color(0xFF06182A);
    return DragTarget<PackItem>(
      onWillAcceptWithDetails: (_) {
        header.motion.hover(true);
        return true;
      },
      onLeave: (_) => header.motion.hover(false),
      onAcceptWithDetails: (drop) {
        header.motion.hover(false);
        header.onDropped(drop.data, drop.offset);
      },
      builder: (context, _, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: sceneBars(trek.scene),
        child: Material(
          type: MaterialType.transparency,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  top: -shrink * .42,
                  left: 0,
                  right: 0,
                  height: maxExtent,
                  // Held still: the bag is what moves here.
                  child: Diorama(scene: trek.scene, alive: false),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-1, -.35),
                        radius: 1,
                        colors: [
                          (white ? night : Colors.white).withValues(alpha: lerp(.5, .1, t)),
                          (white ? night : Colors.white).withValues(alpha: 0),
                        ],
                      ),
                    ),
                    child: ColoredBox(
                      color: light.skyTop.withValues(alpha: clamp01(t * 1.15 - .15) * .92),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: RidgeEdge.height,
                  child: RidgeEdge(color: ground, open: 1 - t, seed: trek.scene.seed),
                ),
                _bag(context, shrink, t),
                _words(context, t, white, math.max(minExtent, maxExtent - shrink)),
                Positioned(
                  top: top + 8,
                  left: Space.sideOf(context),
                  child: RoundAction(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    onScene: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// How wide the drawing is, and with that how much room is left for words.
  double _bagHeight(double t) => lerp(open * .8, _shut - 14, t);

  double _bagWidth(double t) => _bagHeight(t) * BagBox.bounds.width / BagBox.bounds.height;

  Widget _bag(BuildContext context, double shrink, double t) => Positioned(
    right: Space.sideOf(context) - Space.gutter + lerp(4, 0, t),
    bottom: lerp(3, 1, t),
    width: _bagWidth(t),
    height: _bagHeight(t),
    child: Semantics(
      image: true,
      label: header.plan.ready
          ? 'Your rucksack, closed. Every essential is in.'
          : 'Your rucksack, open. ${header.plan.packed.length} things packed.',
      child: RepaintBoundary(
        child: CustomPaint(
          key: header.bagKey,
          painter: RucksackPainter(header.motion, night: context.palette.night),
        ),
      ),
    ),
  );

  Widget _words(BuildContext context, double t, bool white, double height) {
    final plan = header.plan;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final halo = white ? const Color(0xFF071C2E) : Colors.white;
    final glow = [
      Shadow(color: halo.withValues(alpha: .55), blurRadius: 14),
      Shadow(color: halo.withValues(alpha: .35), blurRadius: 3),
    ];
    TextStyle on(TextStyle style) => style.copyWith(color: ink, shadows: glow);
    final essentials = plan.ready
        ? 'All ${plan.essentials} essentials are in'
        : '${plan.essentialsIn} of ${plan.essentials} essentials';
    final name = header.trek.name;
    final title = on(Type.display).copyWith(fontSize: lerp(28, 18, t));
    // The left edge of the bag itself. Words may run over the boots' share.
    final body = _bagWidth(t) * (1 - 64 / BagBox.bounds.width);
    final from = lerp(top + 66, top + 18, t);
    final side = Space.sideOf(context);
    final room = Size(
      math.max(96, MediaQuery.sizeOf(context).width - 2 * side + Space.gutter - body),
      math.max(40, height - from - lerp(34, 6, t)),
    );
    return Positioned(
      left: side,
      top: from,
      width: room.width,
      height: room.height,
      child: IgnorePointer(
        // On a short phone with large letters this shrinks as one, rather than
        // running down into the snow.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: room.width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _folding(
                  t,
                  ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 1),
                      child: Text('Packing for', style: on(Type.smallStrong)),
                    ),
                  ),
                ),
                Padding(
                  // Only moves aside once it is level with the back button.
                  padding: EdgeInsets.only(left: 58 * clamp01(t * 2 - 1)),
                  child: Semantics(
                    header: true,
                    label: 'Packing for $name',
                    excludeSemantics: true,
                    child: t > .55 || !name.contains(' ')
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(name, maxLines: 1, style: title),
                          )
                        : SnugText(name, lines: 3, style: title),
                  ),
                ),
                SizedBox(height: lerp(12, 20, t)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: RollingNumber(
                    // Rounded first, or the last wheel would stop between digits.
                    (plan.carriedGrams / 100).round() / 10,
                    decimals: 1,
                    suffix: ' kg',
                    style: on(Type.figure(lerp(46, 29, t))),
                    suffixStyle: on(Type.figure(lerp(24, 17, t), weight: 560)),
                    semanticsLabel: '${weightOf(plan.carriedGrams)} $_where',
                  ),
                ),
                SizedBox(height: lerp(3, 1, t)),
                ExcludeSemantics(child: Text(_where, style: on(Type.smallStrong))),
                if (plan.wornGrams > 0)
                  _folding(t, Text('and ${weightOf(plan.wornGrams)} worn', style: on(Type.small))),
                SizedBox(height: lerp(12, 2, t)),
                Text(essentials, style: on(Type.small)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _where => header.carriedForYou ? 'packed' : 'on your back';

  /// There while the header is open, gone by the time it is a bar.
  static Widget _folding(double t, Widget child) => ClipRect(
    child: Align(
      alignment: Alignment.topLeft,
      heightFactor: 1 - t,
      child: Opacity(opacity: clamp01(1 - t * 2.4), child: child),
    ),
  );

  @override
  bool shouldRebuild(_Delegate old) =>
      old.header.plan != header.plan ||
      old.header.trek != header.trek ||
      old.header.carriedForYou != header.carriedForYou ||
      old.top != top ||
      old.open != open ||
      old.ground != ground;
}
