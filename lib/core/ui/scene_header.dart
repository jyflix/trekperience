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
    final shade = white ? const Color(0xFF071C2E) : Colors.white;
    final glow = [
      Shadow(color: shade.withValues(alpha: .6), blurRadius: 10),
      Shadow(color: shade.withValues(alpha: .75), blurRadius: 4),
    ];
    final side = Space.sideOf(context);
    final left = side + (onBack == null ? 0 : 58);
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
        // Folded up there is only sky left to see.
        alive: t < 1,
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
                // Scrolled over, it has nothing to fly from: the whole picture
                // would jump out over the words on the page.
                child: HeroMode(enabled: t < .15, child: h.wrapScene?.call(diorama) ?? diorama),
              ),
              // Turns the closed bar into a strip of this sky.
              Positioned.fill(
                child: _arriving(
                  IgnorePointer(
                    child: ColoredBox(
                      color: _behind(
                        ink,
                        light.skyTop,
                        shade,
                      ).withValues(alpha: clamp01(t * 1.15 - .15) * .94),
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
              Positioned(
                left: lerp(side, left, t),
                right: side + (onBack == null ? beside : beside * t),
                top: titleY,
                child: _arriving(
                  CustomPaint(
                    painter: _DeeperSky(
                      Color.lerp(light.skyTop, shade, .5)!,
                      above: titleY,
                      strength: lerp(.53, 0, clamp01(t * 1.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (h.kicker case final kicker?)
                          ClipRect(
                            clipper: const _WithHeadroom(),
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
                              child: SnugText(
                                detail,
                                lines: 2,
                                style: Type.bodyStrong.copyWith(color: ink, shadows: glow),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              // Over the sky that is deepened for the title, which may reach down to it.
              if (h.foot case final foot?)
                Positioned(
                  left: side,
                  right: side,
                  bottom: 34 - shrink * .12,
                  child: _arriving(
                    IgnorePointer(
                      ignoring: t > .4,
                      child: Opacity(opacity: clamp01(1 - t * 2.2), child: foot),
                    ),
                  ),
                ),
              Positioned(
                top: top + 8,
                left: side,
                right: side,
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

  /// [sky], moved towards [shade] until words in [ink] can be read on it.
  static Color _behind(Color ink, Color sky, Color shade) {
    final inkShine = ink.computeLuminance() + .05;
    for (var k = 0.0; k < 1; k += .05) {
      final colour = Color.lerp(sky, shade, k)!;
      final shine = colour.computeLuminance() + .05;
      if (math.max(shine, inkShine) / math.min(shine, inkShine) > 4.7) return colour;
    }
    return shade;
  }

  @override
  bool shouldRebuild(_Delegate old) => true;
}

/// Leaves room above a line for what stands out of it: the vowel signs of
/// Devanagari do.
class _WithHeadroom extends CustomClipper<Rect> {
  const _WithHeadroom();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-12, -12, size.width + 12, size.height);

  @override
  bool shouldReclip(_WithHeadroom old) => false;
}

/// Deepens the sky from the top down to just below the words, the way a
/// polarising filter does. It is painted from behind the words, because only
/// they know how many lines they take.
class _DeeperSky extends CustomPainter {
  _DeeperSky(this.color, {required this.above, required this.strength});

  final Color color;

  /// How far below the top of the scene the words begin.
  final double above;
  final double strength;

  /// What it takes to fade out again.
  static const _fade = 84.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength == 0) return;
    // Wider than any screen on either side; the header clips it.
    final sky = Rect.fromLTRB(-3000, -above, 3000, size.height + _fade);
    final words = (above + size.height) / sky.height;
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, above / sky.height, words, lerp(words, 1, .5), 1],
          colors: [
            for (final share in const [.85, 1.05, .96, .4, 0.0])
              color.withValues(alpha: strength * share),
          ],
        ).createShader(sky),
    );
  }

  @override
  bool shouldRepaint(_DeeperSky old) =>
      old.color != color || old.above != above || old.strength != strength;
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
