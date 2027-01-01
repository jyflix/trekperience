import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';

/// Carries one face across the screen. In the hand it trails a little behind
/// the finger and leans into the way it goes; let go, it lands on a spring.
class FaceFlight extends ChangeNotifier {
  FaceFlight(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;

  /// Who is in the air, or null.
  AppUser? face;

  /// Where the middle of the face is.
  Offset at = Offset.zero;

  /// 1 in the hand, 0 when put down.
  double lift = 0;
  double lean = 0;

  /// Runs on every frame in the hand, with the seconds since the last one.
  void Function(double seconds)? whileHeld;

  Offset _want = Offset.zero;
  SpringSimulation? _x, _y;
  double _clock = 0, _letGoAt = 0;
  VoidCallback? _landed;

  bool get isHeld => face != null && _x == null;

  void take(AppUser who, Offset from) {
    _land();
    face = who;
    at = _want = from;
    lift = lean = 0;
    _clock = 0;
    if (!_ticker.isActive) _ticker.start();
    notifyListeners();
  }

  void follow(Offset to) => _want = to;

  /// Lets go. [velocity] carries a throw on for a moment.
  void letGo(Offset target, {Offset velocity = Offset.zero, VoidCallback? onLanded}) {
    if (face == null) return;
    final spring = Motion.give;
    _letGoAt = _clock;
    _x = SpringSimulation(spring, at.dx, target.dx, velocity.dx);
    _y = SpringSimulation(spring, at.dy, target.dy, velocity.dy);
    _want = target;
    _landed = onLanded;
  }

  void _tick(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6;
    final dt = math.min(.05, math.max(0.0, now - _clock));
    _clock = now;
    final x = _x, y = _y;
    if (x == null || y == null) {
      final near = 1 - math.exp(-dt * 24);
      final away = _want - at;
      at += away * near;
      lift = lerp(lift, 1, 1 - math.exp(-dt * 14));
      lean = lerp(lean, (away.dx * .012).clamp(-.3, .3), near);
      whileHeld?.call(dt);
    } else {
      final t = now - _letGoAt;
      at = Offset(x.x(t), y.x(t));
      lift = clamp01(lift - dt * 4);
      lean = lerp(lean, 0, 1 - math.exp(-dt * 16));
      // The last wobble is smaller than a pixel.
      if (x.isDone(t) && y.isDone(t) || t > .9) _land();
    }
    notifyListeners();
  }

  void _land() {
    if (face == null) return;
    face = null;
    _x = _y = null;
    _ticker.stop();
    final landed = _landed;
    _landed = null;
    landed?.call();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// The face in the air. Goes on top of everything else in a [Stack].
class FlyingFace extends StatelessWidget {
  const FlyingFace(this.flight, {required this.size, super.key});

  final FaceFlight flight;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: flight,
      builder: (context, _) {
        final face = flight.face;
        if (face == null) return const SizedBox.shrink();
        return Transform.translate(
          offset: flight.at - Offset(size / 2, size / 2),
          child: Align(
            alignment: Alignment.topLeft,
            child: Transform.rotate(
              angle: flight.lean,
              child: Transform.scale(
                scale: 1 + .22 * flight.lift,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.palette.surface,
                      width: 3 * flight.lift,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  child: Avatar(initials: face.initials, role: face.role, size: size),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
