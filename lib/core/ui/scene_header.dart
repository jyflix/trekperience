import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/landing.dart';
import '../motion/travel.dart';
import '../scenery/diorama.dart';
import '../scenery/light.dart';
import '../scenery/noise.dart' show clamp01, lerp;
import '../scenery/scene_spec.dart';
import '../theme/palette.dart';
import '../theme/space.dart';
import '../theme/theme.dart';
import '../theme/type.dart';
import 'controls.dart';
import 'snug_text.dart';

/// Status bar icons that stay legible over [scene] at [hour], or at its own
/// hour. [SceneHeader] sees to it by itself; this is for any other scene that
/// reaches the top of the screen.
SystemUiOverlayStyle sceneBars(SceneSpec scene, [double? hour]) =>
    Light.at(hour ?? scene.hour, scene.air).wantsWhiteText
    ? TrailTheme.overScene
    : TrailTheme.overPale;

/// A diorama at the top of a page that folds into a slim bar as you scroll.
///
/// The page below is the nearest ridge: its edge cuts into the scene and
/// flattens out as the header closes. Use it as the first sliver.
class SceneHeader extends StatelessWidget {
  const SceneHeader({
    required this.scene,
    required this.title,
    this.kicker,
    this.detail,
    this.actions = const [],
    this.hour,
    this.height = 320,
    this.trekker,
    this.moonPhase = .62,
    this.foot,
    this.onBack,
    this.wrapScene,
    this.ridgeColor,
    super.key,
  });

  final SceneSpec scene;
  final String title;

  /// A line above the title, such as the place in Devanagari or the date.
  final Widget? kicker;

  /// A line under the title.
  final String? detail;
  final List<Widget> actions;

  /// Hour of day to light the scene at. Defaults to the scene's own.
  final double? hour;

  /// Open height, not counting the status bar.
  final double height;
  final double? trekker;
  final double moonPhase;

  /// Sits at the bottom of the scene, just above the ridge.
  final Widget? foot;

  /// What the back button does. There is one whenever there is somewhere to go
  /// back to, so this is only needed to do something else first.
  final VoidCallback? onBack;

  /// Wraps the diorama, for example in a hero.
  final Widget Function(Widget diorama)? wrapScene;

  /// Defaults to the page's ground.
  final Color? ridgeColor;

  @override
  Widget build(BuildContext context) => Landing(
    enabled: wrapScene != null,
    builder: (context, landed) => SliverPersistentHeader(
      pinned: true,
      delegate: _Delegate(
        this,
        landed: landed,
        onBack:
            onBack ??
            (Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null),
        top: MediaQuery.paddingOf(context).top,
        ridge: ridgeColor ?? context.palette.ground,
      ),
    ),
  );
}

class _Delegate extends SliverPersistentHeaderDelegate {
  _Delegate(
    this.h, {
    required this.landed,
    required this.onBack,
    required this.top,
    required this.ridge,
  });

  final SceneHeader h;
  final Animation<double> landed;
  final VoidCallback? onBack;
  final double top;
  final Color ridge;

  static const _bar = 62.0;

  @override
  double get maxExtent => h.height + top;

  @override
  double get minExtent => _bar + top;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    final light = Light.at(h.hour ?? h.scene.hour, h.scene.air);
    final white = light.wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final glow = [
      Shadow(
        color: (white ? const Color(0xFF071C2E) : Colors.white).withValues(alpha: .55),
        blurRadius: 14,
      ),
      Shadow(
        color: (white ? const Color(0xFF071C2E) : Colors.white).withValues(alpha: .35),
        blurRadius: 3,
      ),
    ];
    final left = Space.gutter + (onBack == null ? 0 : 58);
    // The title sits high, in the sky, and slides into the bar.
    final titleY = lerp(top + (onBack == null ? 11 : 66), top + 20, t);
    final beside = h.actions.length * 54.0;
    final diorama = TiltBuilder(
      builder: (_, tilt) => Diorama(
        scene: h.scene,
        hour: h.hour,
        shift: tilt,
        trekker: h.trekker,
        moonPhase: h.moonPhase,
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(h.scene, h.hour),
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
                child: h.wrapScene?.call(diorama) ?? diorama,
              ),
              // Keeps text readable over any sky, and turns the closed bar into
              // a strip of that sky.
              Positioned.fill(
                child: _arriving(
                  IgnorePointer(
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        // Only behind the words: a wash over the whole sky would
                        // take the sunrise out of it.
                        gradient: RadialGradient(
                          center: const Alignment(-.85, -.62),
                          radius: .95,
                          colors: [
                            (white ? const Color(0xFF06182A) : Colors.white).withValues(
                              alpha: lerp(.42, .12, t),
                            ),
                            (white ? const Color(0xFF06182A) : Colors.white).withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: ColoredBox(
                        color: light.skyTop.withValues(alpha: clamp01(t * 1.15 - .15) * .92),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: -1,
                height: 30,
                child: AnimatedBuilder(
                  animation: landed,
                  builder: (_, _) =>
                      RidgeEdge(color: ridge, open: (1 - t) * landed.value, seed: h.scene.seed),
                ),
              ),
              if (h.foot case final foot?)
                Positioned(
                  left: Space.gutter,
                  right: Space.gutter,
                  bottom: 34 - shrink * .12,
                  child: _arriving(
                    IgnorePointer(
                      ignoring: t > .4,
                      child: Opacity(opacity: clamp01(1 - t * 2.2), child: foot),
                    ),
                  ),
                ),
              Positioned(
                left: lerp(Space.gutter, left, t),
                right: Space.gutter + (onBack == null ? beside : beside * t),
                top: titleY,
                child: _arriving(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (h.kicker case final kicker?)
                        ClipRect(
                          child: Align(
                            alignment: Alignment.topLeft,
                            heightFactor: 1 - t,
                            child: Opacity(
                              opacity: clamp01(1 - t * 2.4),
                              child: DefaultTextStyle.merge(
                                style: Type.smallStrong.copyWith(color: ink, shadows: glow),
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: kicker,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Semantics(
                        header: true,
                        child: SnugText(
                          h.title,
                          lines: t > .55 ? 1 : 2,
                          style: Type.display.copyWith(
                            color: ink,
                            fontSize: lerp(30, 18, t),
                            shadows: glow,
                          ),
                        ),
                      ),
                      if (h.detail case final detail?)
                        Opacity(
                          opacity: clamp01(1 - t * 2.4),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              detail,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Type.bodyStrong.copyWith(color: ink, shadows: glow),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: top + 8,
                left: Space.gutter,
                right: Space.gutter,
                child: _arriving(
                  Row(
                    children: [
                      if (onBack case final back?)
                        RoundAction(
                          icon: Icons.arrow_back_rounded,
                          label: 'Back',
                          onPressed: back,
                          onScene: true,
                        ),
                      const Spacer(),
                      for (final a in h.actions) ...[const SizedBox(width: 8), a],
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

  Widget _arriving(Widget child) => FadeTransition(opacity: landed, child: child);

  @override
  bool shouldRebuild(_Delegate old) => true;
}

/// The page's own skyline, cut into the bottom of a scene. Lay it over the
/// scene's lower edge, 30 high, wherever a diorama meets the page.
class RidgeEdge extends StatelessWidget {
  const RidgeEdge({this.color, this.open = 1, this.seed = 7, super.key});

  /// Defaults to the page colour.
  final Color? color;

  /// 1 a full ridge, 0 a flat line.
  final double open;
  final int seed;

  static const double height = 30;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: const Size(double.infinity, height),
      painter: _EdgePainter(color ?? context.palette.ground, open, seed),
    ),
  );
}

class _EdgePainter extends CustomPainter {
  _EdgePainter(this.color, this.open, this.seed);

  final Color color;
  final double open;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, size.height);
    final s = seed * .73;
    for (var x = 0.0; x <= size.width + 4; x += 4) {
      final u = x / size.width;
      final y =
          math.pow(math.sin(u * 3.0 + s).abs(), 1.4) * 12 +
          math.sin(u * 11 + s * 2).abs() * 5 +
          math.sin(u * 29 + s * 3) * 1.4 +
          4;
      path.lineTo(x, size.height - y * open - 1);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.open != open || old.color != color || old.seed != seed;
}
