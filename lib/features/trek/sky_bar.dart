import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/scene_hero.dart';
import '../../core/motion/landing.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../domain/models/trek.dart';
import 'sun_scene.dart';
import 'sun_time.dart';

/// The sky behind something pinned under the bar: the painted hour it shows,
/// and how near it is, 0 to 1.
typedef SkyBelow = ({double hour, double near});

/// The top of a trek's page: its country under a sun you can move, folding
/// into a strip of the same sky.
///
/// The actions stand low in the picture, where a thumb reaches them and where
/// they leave the sky to the sun. The ridge carries them up into the bar.
class SkyBar extends StatefulWidget {
  const SkyBar({
    required this.trek,
    required this.time,
    required this.moonPhase,
    required this.height,
    this.below,
    this.scene,
    this.title,
    this.wrapScene,
    this.home = true,
    this.actions = const [],
    super.key,
  });

  final Trek trek;

  /// Defaults to the trek's own.
  final SceneSpec? scene;

  /// Stands in the folded bar. Defaults to the trek's name.
  final String? title;

  /// Wraps the diorama. On the trek's own page, where this is null, it is the
  /// place a card's scene lands.
  final Widget Function(Widget diorama)? wrapScene;

  /// Whether the light drifts back to now after it has been let go.
  final bool home;
  final SunTime time;
  final double moonPhase;

  /// Open height, counting the status bar.
  final double height;

  /// The bar takes on this sky as it comes near, so that the two read as one.
  final ValueListenable<SkyBelow>? below;
  final List<Widget> actions;

  SceneSpec get shown => scene ?? trek.scene;

  /// The bar when it is folded, not counting the status bar.
  static const double folded = 62;

  @override
  State<SkyBar> createState() => _SkyBarState();
}

class _SkyBarState extends State<SkyBar> {
  @override
  Widget build(BuildContext context) => Landing(
    enabled: widget.wrapScene == null,
    builder: (context, landed) => _Sunrise(
      landed: landed,
      time: widget.time,
      paintedHour: widget.shown.hour,
      child: SliverPersistentHeader(
        pinned: true,
        delegate: _SkyBarDelegate(
          widget,
          landed: landed,
          onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
          top: MediaQuery.paddingOf(context).top,
          ground: context.palette.ground,
        ),
      ),
    ),
  );
}

/// Holds the scene at the hour its card showed until the page has landed, then
/// lets the sun come up.
class _Sunrise extends StatefulWidget {
  const _Sunrise({
    required this.landed,
    required this.time,
    required this.paintedHour,
    required this.child,
  });

  final Animation<double> landed;
  final SunTime time;
  final double paintedHour;
  final Widget child;

  @override
  State<_Sunrise> createState() => _SunriseState();
}

class _SunriseState extends State<_Sunrise> {
  bool _risen = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // With less movement the page simply opens at this hour.
    if (MediaQuery.disableAnimationsOf(context)) {
      _risen = true;
      return;
    }
    widget.time.wait(paintedHour: widget.paintedHour);
    widget.landed.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  void _follow() {
    if (!mounted || _risen || widget.landed.value == 0) return;
    // The first frame claims to have landed while the flight is measured.
    if (ModalRoute.of(context)?.offstage ?? false) return;
    _risen = true;
    widget.landed.removeListener(_follow);
    widget.time.rise(still: Motion.reduced(context));
  }

  @override
  void dispose() {
    widget.landed.removeListener(_follow);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _SkyBarDelegate extends SliverPersistentHeaderDelegate {
  _SkyBarDelegate(
    this.bar, {
    required this.landed,
    required this.onBack,
    required this.top,
    required this.ground,
  });

  final SkyBar bar;
  final Animation<double> landed;
  final VoidCallback? onBack;
  final double top;
  final Color ground;

  @override
  double get maxExtent => bar.height;

  @override
  double get minExtent => SkyBar.folded + top;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    final trek = bar.trek;
    final extent = maxExtent - shrink;
    return Material(
      type: MaterialType.transparency,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              top: -shrink * .42,
              left: 0,
              right: 0,
              height: maxExtent,
              child: SunScene(
                scene: bar.shown,
                time: bar.time,
                moonPhase: bar.moonPhase,
                alive: t < 1,
                home: bar.home,
                wrap:
                    bar.wrapScene ??
                    (diorama) => SceneHero.page(
                      trekId: trek.id,
                      scene: trek.scene,
                      // The folded bar is plain sky, so the page just fades.
                      seen: t < 1 ? (extent + shrink * .42) / maxExtent : 0,
                      child: diorama,
                    ),
              ),
            ),
            Positioned.fill(
              child: _Strip(bar: bar, closed: t, inset: top + 8, hasBack: onBack != null),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              height: RidgeEdge.height,
              child: AnimatedBuilder(
                animation: landed,
                builder: (_, _) =>
                    RidgeEdge(color: ground, open: (1 - t) * landed.value, seed: trek.scene.seed),
              ),
            ),
            if (bar.wrapScene == null)
              Positioned(
                left: Space.sideOf(context),
                bottom: 42,
                child: FadeTransition(
                  opacity: landed,
                  child: _ToTheStars(
                    time: bar.time,
                    trekId: trek.id,
                    folding: t,
                    room:
                        MediaQuery.sizeOf(context).width -
                        Space.sideOf(context) * 2 -
                        bar.actions.length * 54 -
                        8,
                  ),
                ),
              ),
            if (onBack case final back?)
              Positioned(
                top: top + 8,
                left: Space.sideOf(context),
                child: FadeTransition(
                  opacity: landed,
                  child: RoundAction(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onPressed: back,
                    onScene: true,
                  ),
                ),
              ),
            Positioned(
              right: Space.sideOf(context),
              // Riding on the ridge until there is a bar to rest in.
              top: (extent - 46 - 42).clamp(top + 8, double.infinity),
              child: FadeTransition(
                opacity: landed,
                child: Row(
                  children: [
                    for (final (i, action) in bar.actions.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      action,
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_SkyBarDelegate old) => true;
}

/// Once the sun is down, the way to the stars over the camp.
class _ToTheStars extends StatelessWidget {
  const _ToTheStars({
    required this.time,
    required this.trekId,
    required this.folding,
    required this.room,
  });

  final SunTime time;
  final String trekId;

  /// 0 while the scene is open, 1 when it is a bar.
  final double folding;

  /// How wide it may be before it runs into the actions.
  final double room;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: time,
    builder: (context, _) {
      final dark = clamp01(Light.at(time.painted).night * 2.4 - .6);
      final shown = time.opening ? 0.0 : dark * clamp01(1 - folding * 3);
      void open() => context.push(Routes.sky(trekId));
      return IgnorePointer(
        ignoring: shown < .5,
        child: ExcludeSemantics(
          excluding: shown < .5,
          child: Opacity(
            opacity: shown,
            child: room < 128
                ? RoundAction(
                    icon: Icons.auto_awesome_outlined,
                    label: 'The night sky',
                    onPressed: open,
                    onScene: true,
                  )
                : Pressable(
                    onTap: open,
                    label: 'The night sky',
                    focusRadius: BorderRadius.circular(23),
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      decoration: BoxDecoration(
                        color: const Color(0x66101B24),
                        borderRadius: BorderRadius.circular(23),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome_outlined, size: 20, color: Colors.white),
                          const SizedBox(width: 8),
                          Text('The stars', style: Type.smallStrong.tint(Colors.white)),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      );
    },
  );
}

/// The strip of sky the header folds into, with the trek's name.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.bar,
    required this.closed,
    required this.inset,
    required this.hasBack,
  });

  final SkyBar bar;
  final double closed;
  final double inset;
  final bool hasBack;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([bar.time, bar.below]),
    builder: (context, _) {
      final below = bar.below?.value ?? (hour: 0.0, near: 0.0);
      final sky = Color.lerp(
        Light.at(bar.time.painted, bar.shown.air).skyTop,
        Light.at(below.hour).skyTop,
        below.near,
      )!;
      final white = sky.computeLuminance() < .3;
      final name = clamp01(closed * 4 - 3);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: white ? TrailTheme.overScene : TrailTheme.bars(Palette.day),
        child: IgnorePointer(
          ignoring: closed < 1,
          child: ColoredBox(
            color: sky.withValues(alpha: clamp01(closed * 1.6 - .6)),
            child: name == 0
                ? const SizedBox.expand()
                : Padding(
                    padding: EdgeInsets.fromLTRB(
                      Space.sideOf(context) + (hasBack ? 58 : 0),
                      inset,
                      Space.sideOf(context) + bar.actions.length * 54 + 4,
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        height: 46,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ExcludeSemantics(
                            child: Transform.translate(
                              offset: Offset(0, lerp(10, 0, name)),
                              child: Text(
                                bar.title ?? bar.trek.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Type.heading.copyWith(
                                  color: (white ? Colors.white : const Color(0xFF0E1D26))
                                      .withValues(alpha: name),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
    },
  );
}
