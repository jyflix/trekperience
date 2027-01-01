import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverScrollHeaderStretchConfiguration;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../domain/role.dart';
import 'fire.dart';
import 'fire_painter.dart';

/// The camp at night, at the top of the campfire. The fire answers to touch and
/// to the page being pulled down; when the page scrolls up, it shrinks into a
/// small flame beside the title.
class FireHeader extends StatefulWidget {
  const FireHeader({
    required this.fire,
    required this.size,
    required this.caps,
    required this.detail,
    required this.moonPhase,
    required this.onBlow,
    this.action,
    super.key,
  });

  final Fire fire;

  /// How high it should burn, 0 to 1.
  final double size;

  /// Who sits around it, by the cap they wear.
  final List<Role> caps;

  /// The line under the title.
  final String detail;
  final double moonPhase;

  /// What pulling the page down does, for people who cannot pull.
  final VoidCallback onBlow;

  /// Shown once the page has scrolled and its own way in is out of sight.
  final Widget? action;

  /// From the bottom of the header to the ground the fire stands on.
  static const double _foot = 64;

  /// Open height below the status bar, on a [screen] of this size. A short one
  /// keeps more of itself for what people wrote.
  static double heightOn(Size screen) => (screen.height * .4).clamp(236.0, 334.0);

  /// Where the fire is on an unscrolled page.
  static Offset heart(Size screen, double top) =>
      Offset(screen.width / 2, top + heightOn(screen) - _foot - _unitOn(screen) * .3);

  static double _unitOn(Size screen) =>
      math.min(screen.width * .40, heightOn(screen) * .46).clamp(96.0, 168.0);

  @override
  State<FireHeader> createState() => _FireHeaderState();
}

class _FireHeaderState extends State<FireHeader> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  double _last = 0;

  void _tick(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6;
    final dt = (now - _last).clamp(0.0, 1 / 24);
    _last = now;
    if (dt > 0) widget.fire.step(dt);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _feed();
  }

  @override
  void didUpdateWidget(FireHeader old) {
    super.didUpdateWidget(old);
    _feed();
  }

  void _feed() {
    widget.fire.size = widget.size;
    if (Motion.reduced(context)) {
      _ticker.stop();
      widget.fire.hold();
    } else if (!_ticker.isActive) {
      _last = 0;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
    pinned: true,
    delegate: _Delegate(
      widget,
      screen: MediaQuery.sizeOf(context),
      top: MediaQuery.paddingOf(context).top,
      ridge: context.palette.ground,
      onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
    ),
  );
}

class _Delegate extends SliverPersistentHeaderDelegate {
  _Delegate(
    this.h, {
    required this.screen,
    required this.top,
    required this.ridge,
    required this.onBack,
  });

  final FireHeader h;
  final Size screen;
  final double top;
  final Color ridge;
  final VoidCallback? onBack;

  static const _bar = 62.0;

  static const _camp = SceneSpec(
    seed: 11,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.conifer,
    hour: 2.4,
    relief: .6,
    snowline: .85,
  );

  @override
  double get maxExtent => FireHeader.heightOn(screen) + top;

  @override
  double get minExtent => _bar + top;

  /// Lets a pull make the picture taller instead of opening a gap above it.
  @override
  final stretchConfiguration = OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => LayoutBuilder(
    builder: (context, box) {
      final t = clamp01(shrink / (maxExtent - minExtent));
      final pulled = box.maxHeight > maxExtent ? box.maxHeight / maxExtent : 1.0;
      final side = Space.sideOf(context);
      final left = side + (onBack == null ? 0 : 58);
      final place = _place(box.biggest, t, left);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: TrailTheme.overScene,
        child: Material(
          type: MaterialType.transparency,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned(
                    top: -shrink * .42,
                    left: 0,
                    right: 0,
                    height: maxExtent,
                    child: Transform.scale(
                      scale: pulled,
                      alignment: Alignment.topCenter,
                      child: TiltBuilder(
                        builder: (_, tilt) =>
                            Diorama(scene: _camp, shift: tilt, moonPhase: h.moonPhase),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Light.at(_camp.hour).skyTop
                            .withValues(alpha: clamp01(t * 1.15 - .15) * .94),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: _Touchable(
                      fire: h.fire,
                      place: place,
                      label: 'Campfire',
                      hint: 'Blow on it and refresh',
                      onBlow: h.onBlow,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: FirePainter(
                            fire: h.fire,
                            place: place,
                            caps: _fitting(box.maxWidth),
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
                    child: RidgeEdge(color: ridge, open: 1 - t, seed: _camp.seed),
                  ),
                  Positioned(
                    left: lerp(side, left + 31, t),
                    right: side + (h.action == null ? 0 : 54 * t),
                    top: lerp(top + (onBack == null ? 11 : 64), top + 20, t),
                    child: _Words(detail: h.detail, t: t),
                  ),
                  Positioned(
                    top: top + 8,
                    left: side,
                    right: side,
                    child: Row(
                      children: [
                        if (onBack case final back?)
                          RoundAction(
                            icon: Icons.arrow_back_rounded,
                            label: 'Back',
                            onPressed: back,
                            onScene: true,
                          ),
                        const Spacer(),
                        if (h.action case final action?)
                          IgnorePointer(
                            ignoring: t < .7,
                            child: ExcludeSemantics(
                              excluding: t < .7,
                              child: Opacity(opacity: smoothstep(.6, .95, t), child: action),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  FirePlace _place(Size size, double t, double left) {
    final unit = FireHeader._unitOn(screen);
    final open = Offset(size.width / 2, size.height - FireHeader._foot);
    final shut = Offset(left + 12, top + 44);
    final go = smoothstep(.12, 1, t);
    return FirePlace(
      foot: Offset.lerp(open, shut, go)!,
      unit: lerp(unit * (size.height > maxExtent ? size.height / maxExtent : 1), 30, go),
      camp: clamp01(1 - t * 2.1),
    );
  }

  /// As many people as there is room for on both sides.
  List<Role> _fitting(double width) {
    final rows = (width / 2 / FireHeader._unitOn(screen) - .42) ~/ .32;
    return h.caps.take(rows * 2).toList();
  }

  @override
  bool shouldRebuild(_Delegate old) => true;
}

class _Words extends StatelessWidget {
  const _Words({required this.detail, required this.t});

  final String detail;
  final double t;

  static const _glow = [
    Shadow(color: Color(0x8C071C2E), blurRadius: 14),
    Shadow(color: Color(0x59071C2E), blurRadius: 3),
  ];

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Campfire',
            maxLines: 1,
            style: Type.display.copyWith(
              color: Colors.white,
              fontSize: lerp(30, 18, t),
              shadows: _glow,
            ),
          ),
        ),
        Opacity(
          opacity: clamp01(1 - t * 2.4),
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: AnimatedSwitcher(
              duration: Motion.settle,
              // One line is gone before the next one comes.
              switchInCurve: const Interval(.5, 1),
              switchOutCurve: const Interval(.5, 1),
              transitionBuilder: plainFade,
              layoutBuilder: (child, others) =>
                  Stack(alignment: Alignment.topLeft, children: [...others, ?child]),
              child: Text(
                detail,
                key: ValueKey(detail),
                style: Type.bodyStrong.copyWith(color: Colors.white, shadows: _glow),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Lets a finger knock sparks out of the fire.
class _Touchable extends StatelessWidget {
  const _Touchable({
    required this.fire,
    required this.place,
    required this.label,
    required this.hint,
    required this.onBlow,
    required this.child,
  });

  final Fire fire;
  final FirePlace place;
  final String label;
  final String hint;
  final VoidCallback onBlow;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: label,
    onTapHint: hint,
    onTap: onBlow,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: (touch) {
        final at = place.toFire(touch.localPosition);
        // Only the fire itself: the rest of the night stays quiet.
        if (at.dx.abs() > .55 || at.dy < -.25 || at.dy > 1.25) return;
        Haptics.tick();
        if (!Motion.reduced(context)) fire.poke(at.dx, at.dy);
      },
      child: child,
    ),
  );
}
