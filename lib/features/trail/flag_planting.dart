import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/scene_header.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'climb_line.dart';
import 'trail_plan.dart';
import 'trail_scene.dart';

/// The end of a walk. The edge of the page turns into the climb they have just
/// done, and a flag goes into its highest point: the summit for some, the place
/// they wisely turned round for others.
class FlagPlanting extends ConsumerStatefulWidget {
  const FlagPlanting({
    required this.trek,
    required this.walk,
    required this.log,
    required this.onDone,
    super.key,
  });

  final Trek trek;

  /// The walk as it was when it ended, for the light and the walkers.
  final LiveTrek walk;
  final TrekLog log;

  /// Called once, when the flag has been seen or the screen is tapped.
  final VoidCallback onDone;

  @override
  ConsumerState<FlagPlanting> createState() => _FlagPlantingState();
}

class _FlagPlantingState extends ConsumerState<FlagPlanting> with SingleTickerProviderStateMixin {
  late final _play = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final _climb = ClimbLine.of(widget.log, widget.trek);
  bool _struck = false, _left = false;

  /// Where the app is while the flag is what there is to see.
  late final String _here;

  /// The scene grows by this much to make room for the climb in front of it,
  /// and by less where the words below need the room too.
  static double _moreOf(BuildContext context) => WalkScene.isShort(context) ? 56 : 96;

  @override
  void initState() {
    super.initState();
    _here = GoRouter.of(context).state.uri.path;
    _play
      ..addListener(() {
        if (!_struck && _play.value >= FlagPainter.strike) {
          _struck = true;
          Haptics.strike();
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _leave();
      })
      ..forward();
  }

  void _leave() {
    if (_left) return;
    if (GoRouter.of(context).state.uri.path != _here) {
      // SOS or a reminder has come up over the flag, and stays. The story is
      // told once the flag is seen again: what is covered does not move.
      _play.forward(from: .97);
      return;
    }
    _left = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final now = ref.watch(clockProvider)();
    final hour = hoursSinceStart(widget.walk, now) % 24;
    final base = MediaQuery.paddingOf(context).top + WalkScene.heightOf(context) + _moreOf(context);
    final still = Motion.reduced(context);
    final log = widget.log;
    final atTop = log.maxAltitudeM >= widget.trek.high.altitudeM - 15;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(widget.trek.scene, hour),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The second tap of a slow thumb was meant for the button before this.
        onTap: () => _play.value > .16 ? _leave() : null,
        child: Semantics(
          button: true,
          label: 'Go on to the story of this walk',
          child: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: base,
                  child: Diorama(scene: widget.trek.scene, hour: hour, alive: !still),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: FlagPainter(
                      climb: _climb,
                      play: _play,
                      base: base,
                      light: Light.at(hour, widget.trek.scene.air),
                      ground: c.ground,
                      pole: c.ink,
                      cloth: c.sun,
                      still: still,
                    ),
                  ),
                ),
                Positioned(
                  top: base + 26,
                  left: Space.sideOf(context),
                  right: Space.sideOf(context),
                  bottom: MediaQuery.paddingOf(context).bottom + 12,
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _play,
                      curve: still
                          ? Curves.linear
                          : const Interval(.56, .72, curve: Curves.easeOut),
                    ),
                    // There is nothing to scroll here. What large letters push
                    // below the tabs has to come closer instead.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: LayoutBuilder(
                        builder: (context, room) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: room.maxWidth,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  atTop ? widget.trek.high.name : 'You stood at',
                                  style: Type.title.soft(context),
                                ),
                                const SizedBox(height: 6),
                                AltitudeFigure(log.maxAltitudeM, size: 72),
                                const SizedBox(height: 14),
                                Text(
                                  log.simulated
                                      ? 'A simulated walk. Kept in your journal as that.'
                                      : log.finished
                                      ? 'Written into your journal.'
                                      : 'Turning back is part of it. Written into your journal.',
                                  style: Type.body.soft(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The page's ridge becoming a climb, somebody walking the last of it, and a
/// flag being driven into the top.
class FlagPainter extends CustomPainter {
  FlagPainter({
    required this.climb,
    required this.play,
    required this.base,
    required this.light,
    required this.ground,
    required this.pole,
    required this.cloth,
    required this.still,
  }) : super(repaint: play);

  final ClimbLine climb;
  final Animation<double> play;

  /// Where the ridge stands, from the top of the canvas.
  final double base;
  final Light light;
  final Color ground, pole, cloth;
  final bool still;

  /// The moment the pole goes into the ground.
  static const strike = .5;

  static const _seconds = 3.2, _length = 84.0;

  @override
  void paint(Canvas canvas, Size size) {
    final t = still ? 1.0 : play.value;
    final grown = Motion.ascend.transform(clamp01(t / .32));
    final foothill = base - 18;
    final frame = climb.framed(size.width, foothill - 190 * grown, foothill);
    final skyline = climb.skyline(frame, size.width);
    final line = skyline.computeMetrics().first;
    final foot = climb.top(frame);

    // The last metres, slower towards the top as they always are.
    final near = Curves.easeOutSine.transform(clamp01((t - .1) / .32));
    final back = lerp(130, 19, near);
    final slope = crossing(line, foot.dx - back);
    Landmarks.trekker(
      canvas,
      light,
      Offset(slope.dx, math.min(slope.dy, foot.dy + _crest(back)) + 2),
      46,
      near * 21,
    );

    final white = Paint()..color = ground;
    canvas
      ..drawPath(
        Path.from(skyline)
          ..lineTo(size.width + 2, size.height)
          ..lineTo(-2, size.height)
          ..close(),
        white,
      )
      ..drawPath(
        Path()..addPolygon([
          for (var dx = -100.0; dx <= 100; dx += 5)
            Offset(foot.dx + dx, math.min(foot.dy + _crest(dx), base)),
        ], true),
        white,
      );
    _flag(canvas, foot.translate(0, 3), t);
  }

  /// However steep the climb, its top has room for two boots and a flag: how far
  /// the ground may fall away at [dx] from the highest point.
  static double _crest(double dx) => dx * dx / 50;

  void _flag(Canvas canvas, Offset foot, double t) {
    final raised = clamp01((t - .41) / .05);
    if (raised <= 0) return;
    final thrust = clamp01((t - .46) / (strike - .46));
    final lift = 30 * Curves.easeOut.transform(raised) * (1 - thrust * thrust);
    // It quivers after the blow and then stands.
    final after = math.max(0.0, t - strike) * _seconds;
    final shake = still ? 0.0 : math.sin(after * 46) * .07 * math.exp(-after * 5.5);

    if (thrust >= 1 && !still) _snow(canvas, foot, after);
    canvas
      ..save()
      ..translate(foot.dx, foot.dy - lift)
      ..rotate(shake + .035)
      ..drawLine(
        const Offset(0, 4),
        const Offset(0, -_length),
        Paint()
          ..color = pole.withValues(alpha: raised)
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round,
      );
    final open = still ? 1.0 : Motion.ascend.transform(clamp01((t - strike - .02) / .24));
    if (open > 0) {
      final wind = still ? .6 : t * _seconds * 5.2;
      final reach = 50.0 * open;
      double wave(double u) => math.sin(wind - u * 3.4) * 4.2 * u * open;
      final flag = Path()..moveTo(0, -_length);
      for (var i = 1; i <= 12; i++) {
        final u = i / 12;
        flag.lineTo(reach * u, -_length + 15.5 * u + wave(u));
      }
      for (var i = 11; i >= 0; i--) {
        final u = i / 12;
        flag.lineTo(reach * u, -_length + 32 - 16.5 * u + wave(u));
      }
      canvas.drawPath(flag..close(), Paint()..color = cloth);
    }
    canvas.restore();
  }

  /// A puff thrown up where the pole went in.
  void _snow(Canvas canvas, Offset foot, double after) {
    if (after > .9) return;
    final dust = Paint();
    for (var i = 0; i < 12; i++) {
      final angle = -math.pi * (.12 + .76 * i / 11);
      final d = after * (62 + i * 37 % 30);
      canvas.drawCircle(
        foot + Offset(math.cos(angle) * d, math.sin(angle) * d + 150 * after * after),
        lerp(3.4, 1, clamp01(after / .9)) * (.7 + (i % 3) * .25),
        dust..color = Colors.white.withValues(alpha: 1 - clamp01(after / .9)),
      );
    }
  }

  @override
  bool shouldRepaint(FlagPainter old) =>
      old.climb != climb || old.base != base || old.ground != ground || old.still != still;
}
