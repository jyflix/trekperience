import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../domain/domain.dart';
import 'studio_ridge.dart';

/// The world of a trek that is still being written. Every answer that changes
/// it opens in the old one like a clearing in the mist, and the page below
/// cuts into it along the heights of the walk.
class StudioWorld extends StatelessWidget {
  const StudioWorld({
    required this.scene,
    required this.name,
    required this.devanagari,
    required this.route,
    required this.full,
    required this.ridge,
    this.fromKm,
    this.toKm,
    this.feet = false,
    this.onBack,
    this.actions = const [],
    super.key,
  });

  final SceneSpec scene;
  final String name, devanagari;
  final List<Waypoint> route;

  /// The height the scene is painted for. It never changes, so that a smaller
  /// window does not build new mountains.
  final double full;

  /// 1 while the walk is being written: the ridge stands tall and is labelled.
  final double ridge;

  /// The stretch that is being worked on.
  final double? fromKm, toKm;
  final bool feet;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final light = Light.at(scene.hour, scene.air);
    final white = light.wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final veil = white ? const Color(0xFF06182A) : Colors.white;
    final glow = [
      Shadow(color: veil.withValues(alpha: .55), blurRadius: 14),
      Shadow(color: veil.withValues(alpha: .35), blurRadius: 3),
    ];
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, box) => _window(context, box, top: top, ink: ink, veil: veil, glow: glow),
    );
  }

  Widget _window(
    BuildContext context,
    BoxConstraints box, {
    required double top,
    required Color ink,
    required Color veil,
    required List<Shadow> glow,
  }) {
    // Folded up there is only room for one line above the ridge.
    final folded = box.maxHeight - top < 130;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(scene),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: OverflowBox(
                minHeight: full,
                maxHeight: full,
                alignment: const Alignment(0, .5),
                child: TiltBuilder(
                  builder: (_, tilt) => ClearingScene(scene: scene, shift: tilt),
                ),
              ),
            ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(
                      2 * Space.sideOf(context) / MediaQuery.sizeOf(context).width - 1,
                      -.7,
                    ),
                    radius: .95,
                    colors: [veil.withValues(alpha: .42), veil.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              // A hair of overlap, or the sky shines through the seam.
              bottom: -1,
              child: RouteRidge(
                route: route,
                open: ridge,
                seed: scene.seed,
                fromKm: fromKm,
                toKm: toKm,
                feet: feet,
                labelInk: ink,
                labelGlow: glow,
              ),
            ),
            Positioned(
              top: top + 8,
              left: Space.sideOf(context),
              right: Space.sideOf(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onBack case final back?) ...[
                    RoundAction(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onPressed: back,
                      onScene: true,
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
                            name.isEmpty ? 'A new trek' : name,
                            maxLines: folded ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: Type.display.copyWith(
                              color: ink,
                              fontSize: folded ? 20 : 27,
                              height: 1.12,
                              shadows: glow,
                            ),
                          ),
                        ),
                        if (devanagari.isNotEmpty && !folded)
                          Text(
                            devanagari,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Type.hindi(16).copyWith(color: ink, shadows: glow),
                          ),
                      ],
                    ),
                  ),
                  for (final a in actions) ...[const SizedBox(width: 8), a],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A diorama that changes worlds: the new one opens from the middle of the old
/// one and pushes its edge outwards.
class ClearingScene extends StatefulWidget {
  const ClearingScene({required this.scene, this.shift, super.key});

  final SceneSpec scene;
  final ValueListenable<Offset>? shift;

  @override
  State<ClearingScene> createState() => _ClearingSceneState();
}

class _ClearingSceneState extends State<ClearingScene> with SingleTickerProviderStateMixin {
  late final _clear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  )..addStatusListener(_settled);
  SceneSpec? _old;

  void _settled(AnimationStatus status) {
    if (status == AnimationStatus.completed && _old != null) setState(() => _old = null);
  }

  @override
  void didUpdateWidget(ClearingScene old) {
    super.didUpdateWidget(old);
    final was = old.scene, next = widget.scene;
    // The sun just moves; only another place needs a clearing.
    if (was.copyWith(hour: next.hour) == next) return;
    if (Motion.reduced(context)) return;
    _old = was;
    _clear.forward(from: 0);
  }

  @override
  void dispose() {
    _clear.dispose();
    super.dispose();
  }

  /// One world, through a hole that grows while it is the newest.
  Widget _world(SceneSpec scene, double hour, {required bool newest}) {
    // The place without its hour, so that the sun can be moved without
    // building the land again.
    final place = scene.copyWith(hour: 7);
    return AnimatedBuilder(
      key: ValueKey(place),
      animation: _clear,
      builder: (context, child) => ClipPath(
        clipper: _Clearing(newest ? Motion.cross.transform(_clear.value) : 1),
        child: child,
      ),
      child: Diorama(scene: place, hour: hour, shift: widget.shift),
    );
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: widget.scene.hour),
    duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 700),
    curve: Motion.ascend,
    builder: (context, hour, _) => Stack(
      fit: StackFit.expand,
      children: [
        if (_old case final old?) _world(old, hour, newest: false),
        _world(widget.scene, hour, newest: true),
      ],
    ),
  );
}

/// A widening hole with an edge like drifting mist.
class _Clearing extends CustomClipper<Path> {
  const _Clearing(this.t);

  final double t;

  @override
  Path getClip(Size size) {
    if (t >= 1) return Path()..addRect(Offset.zero & size);
    final middle = Offset(size.width * .5, size.height * .62);
    final reach = (size.bottomRight(Offset.zero) - Offset.zero).distance * .85 * t;
    final path = Path();
    for (var i = 0; i <= 72; i++) {
      final a = i / 72 * math.pi * 2;
      final r = reach * (1 + .07 * math.sin(a * 5 + 1) + .04 * math.sin(a * 9 + t * 4));
      final p = middle + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_Clearing old) => old.t != t;
}
