import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/clock.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/domain.dart';
import 'next_stone.dart';
import 'sos_button.dart';
import 'trail_plan.dart';

/// Status bar icons that stay legible over [scene] at [hour].
SystemUiOverlayStyle sceneBars(SceneSpec scene, double hour) =>
    Light.at(hour, scene.air).wantsWhiteText
    ? TrailTheme.overScene
    : TrailTheme.overScene.copyWith(
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
      );

/// A context from which a sheet opens over the whole app. From a tab's own
/// context it would open underneath the tab bar, with its buttons out of reach.
BuildContext overTabs(BuildContext context) => Navigator.of(context, rootNavigator: true).context;

/// The top of a walk: the trek's own country, lit by the hour it is, with the
/// party climbing its path as far as the walk has come.
class WalkScene extends ConsumerWidget {
  const WalkScene({required this.trek, super.key});

  final Trek trek;

  /// Open height, not counting the status bar. The same when the flag goes up,
  /// so the scene stays where it is.
  static double heightOf(BuildContext context) =>
      (isShort(context) ? 262 : 312) +
      // A back button pushes the title down towards the stone.
      (Navigator.of(context).canPop() ? 44 : 0);

  /// On a short phone the figures below need the room more than the sky does.
  static bool isShort(BuildContext context) => MediaQuery.sizeOf(context).height < 700;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(clockProvider);
    final live = ref.watch(
      myLiveTrekProvider.select(
        (l) => (
          hours: hoursSinceStart(l, clock()),
          share: l.alongOf(trek) / trek.routeKm,
          phase: l.phase,
          simulated: l.simulated,
          day: l.day,
          startedAt: l.startedAt,
        ),
      ),
    );
    final days = stagesOf(trek).length;
    return MediaQuery.withClampedTextScaling(
      // Words and stone share a low sky, so there they keep their size.
      maxScaleFactor: isShort(context) ? 1 : 1.25,
      child: _Gliding(
        hours: live.hours,
        share: live.share,
        builder: (context, hours, share) => SceneHeader(
          scene: trek.scene,
          hour: hours % 24,
          height: heightOf(context),
          trekker: share,
          moonPhase: moonPhaseAt(clock()),
          kicker: Text(
            live.simulated
                ? (days > 1 ? 'Simulated, day ${live.day} of $days' : 'Simulated walk')
                : 'Walking since ${Format.time(live.startedAt ?? clock())}',
            style: Type.smallStrong,
          ),
          title: trek.name,
          actions: [
            if (live.simulated && live.phase != LivePhase.arrived) const PaceButton(),
            const SosButton(),
          ],
          foot: NextStone(trek: trek, isSmall: isShort(context)),
          // Nobody walks on the spot during a rest.
          wrapScene: (scene) => TickerMode(enabled: live.phase == LivePhase.running, child: scene),
        ),
      ),
    );
  }
}

/// How fast the simulated days go by. Each tap doubles it, and after four times
/// it is back at one.
class PaceButton extends ConsumerStatefulWidget {
  const PaceButton({super.key});

  @override
  ConsumerState<PaceButton> createState() => _PaceButtonState();
}

class _PaceButtonState extends ConsumerState<PaceButton> {
  @override
  Widget build(BuildContext context) {
    final walk = ref.read(liveTrekProvider.notifier);
    final pace = walk.pace;
    final next = pace >= 4 ? 1 : pace * 2;
    return Pressable(
      onTap: () => setState(() => walk.setPace(next)),
      depth: .08,
      label: 'Simulated pace, $pace times. Tap for $next times',
      focusRadius: BorderRadius.circular(23),
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: const Color(0x66101B24),
          // Keeps the button a button on a night sky.
          border: Border.all(color: const Color(0x66FFFFFF), width: 1.5),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: Motion.quick,
            child: Text(
              '${pace}x',
              key: ValueKey(pace),
              textScaler: TextScaler.noScaling,
              style: Type.figure(20).copyWith(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

/// The walk is told ten times a second. This fills in the frames between, so
/// that the light and the walkers move like light and walkers.
class _Gliding extends ImplicitlyAnimatedWidget {
  const _Gliding({required this.hours, required this.share, required this.builder})
    : super(duration: const Duration(milliseconds: 130));

  final double hours;
  final double share;
  final Widget Function(BuildContext context, double hours, double share) builder;

  @override
  AnimatedWidgetBaseState<_Gliding> createState() => _GlidingState();
}

class _GlidingState extends AnimatedWidgetBaseState<_Gliding> {
  Tween<double>? _hours;
  Tween<double>? _share;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    Tween<double>? glide(Tween<double>? tween, double to) =>
        visitor(tween, to, (v) => Tween<double>(begin: v as double)) as Tween<double>?;
    _hours = glide(_hours, widget.hours);
    _share = glide(_share, widget.share);
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _hours?.evaluate(animation) ?? widget.hours,
    _share?.evaluate(animation) ?? widget.share,
  );
}
