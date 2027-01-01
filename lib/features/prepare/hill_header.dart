import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/rolling_number.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/climb_plan.dart';
import 'hill_motion.dart';
import 'hill_painter.dart';

/// The hill that training climbs. It folds to a strip as the page scrolls, but
/// the walker stays in it: every tick further down is a step that can be seen.
///
/// Dragging it sideways goes to another week.
class HillHeader extends StatelessWidget {
  const HillHeader({
    required this.scene,
    required this.plan,
    required this.motion,
    required this.week,
    required this.onWeek,
    super.key,
  });

  final SceneSpec scene;
  final ClimbPlan plan;
  final HillMotion motion;

  /// The week that is open below.
  final int week;
  final ValueChanged<int> onWeek;

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.of(context);
    return SliverPersistentHeader(
      pinned: true,
      delegate: _Delegate(
        this,
        top: view.padding.top,
        open: (view.size.height * .42).clamp(232.0, 372.0),
        ground: context.palette.ground,
        sun: context.palette.sun,
      ),
    );
  }
}

class _Delegate extends SliverPersistentHeaderDelegate {
  _Delegate(
    this.h, {
    required this.top,
    required this.open,
    required this.ground,
    required this.sun,
  });

  final HillHeader h;
  final double top, open;
  final Color ground, sun;

  static const _shut = 142.0;

  @override
  double get maxExtent => top + open;

  @override
  double get minExtent => top + _shut;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    final side = Space.sideOf(context);
    final light = Light.at(h.scene.hour, h.scene.air);
    final white = light.wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final halo = white ? const Color(0xFF071C2E) : Colors.white;
    final glow = [
      Shadow(color: halo.withValues(alpha: .55), blurRadius: 14),
      Shadow(color: halo.withValues(alpha: .35), blurRadius: 3),
    ];
    TextStyle on(TextStyle style) => style.copyWith(color: ink, shadows: glow);
    final canPop = Navigator.of(context).canPop();
    final open = ClimbPlan.weeks[h.week - 1];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(h.scene),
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
                child: Diorama(scene: h.scene, shift: h.motion.shift, alive: t < 1),
              ),
              // On an upright strip there is no sky left to read words on.
              // Open, the words stand before pale rock, so it darkens behind them.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-.85, -.3),
                      radius: .95,
                      colors: [
                        halo.withValues(alpha: lerp(.46, .12, t)),
                        halo.withValues(alpha: 0),
                      ],
                    ),
                  ),
                  child: ColoredBox(
                    color: light.skyTop.withValues(alpha: clamp01(t * 1.3 - .3) * .7),
                  ),
                ),
              ),
              Positioned.fill(
                child: Semantics(
                  container: true,
                  label: 'A hill with a step for every session',
                  value:
                      'Week ${h.week} of ${ClimbPlan.weeks.length}, ${open.focus}, '
                      '${h.plan.doneIn(open)} of ${open.sessions.length} done',
                  increasedValue: h.week < ClimbPlan.weeks.length ? 'Week ${h.week + 1}' : null,
                  decreasedValue: h.week > 1 ? 'Week ${h.week - 1}' : null,
                  onIncrease: h.week < ClimbPlan.weeks.length ? () => h.onWeek(h.week + 1) : null,
                  onDecrease: h.week > 1 ? () => h.onWeek(h.week - 1) : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onHorizontalDragStart: (_) => h.motion.hold(),
                    onHorizontalDragUpdate: (drag) => h.motion.drag(drag.delta.dx),
                    onHorizontalDragCancel: () => h.onWeek(h.motion.letGo(0)),
                    onHorizontalDragEnd: (drag) =>
                        h.onWeek(h.motion.letGo(drag.velocity.pixelsPerSecond.dx)),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: HillPainter(
                          h.motion,
                          plan: h.plan,
                          scene: h.scene,
                          light: light,
                          sun: sun,
                          open: h.week,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: -1,
                height: RidgeEdge.height,
                child: RidgeEdge(color: ground, open: 1 - t, seed: h.scene.seed),
              ),
              Positioned(
                left: lerp(side, side + (canPop ? 58 : 0), t),
                right: side,
                top: lerp(top + (canPop ? 64 : 12), top + 10, t),
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Training',
                          style: on(Type.display).copyWith(fontSize: lerp(30, 18, t)),
                        ),
                      ),
                      SizedBox(height: lerp(6, 2, t)),
                      MergeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            RollingNumber(h.plan.climbed, style: on(Type.figure(lerp(38, 22, t)))),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                'of ${ClimbPlan.steps} sessions done',
                                style: on(Type.smallStrong),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (h.plan.minutes > 0)
                        ClipRect(
                          child: Align(
                            alignment: Alignment.topLeft,
                            heightFactor: 1 - t,
                            child: Opacity(
                              opacity: clamp01(1 - t * 2.4),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  '${Format.duration(Duration(minutes: h.plan.minutes))} on your legs',
                                  style: on(Type.small),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (canPop)
                Positioned(
                  top: top + 8,
                  left: side,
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
    );
  }

  @override
  bool shouldRebuild(_Delegate old) => true;
}
