import 'dart:math' as math;
import 'dart:ui' show Tangent;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show smoothstep;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/type.dart';
import 'sun_time.dart';

/// A scene whose sun can be taken by the finger and led through the day.
///
/// The sun and the moon are the scenery's own. This lays a ring and the time
/// around whichever of them is up. Dragging anywhere across the sky moves them
/// too, so the finger need not cover what it is moving.
class SunScene extends StatelessWidget {
  const SunScene({
    required this.scene,
    required this.time,
    required this.moonPhase,
    this.alive = true,
    this.home = true,
    this.wrap,
    super.key,
  });

  final SceneSpec scene;
  final SunTime time;
  final double moonPhase;

  /// False stops the scene, for when it is folded away.
  final bool alive;

  /// Whether the light drifts back to now after it has been let go.
  final bool home;

  /// Wraps the diorama alone, for example in a hero.
  final Widget Function(Widget diorama)? wrap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final diorama = TiltBuilder(
        builder: (_, tilt) => ListenableBuilder(
          listenable: time,
          builder: (_, _) => Diorama(
            scene: scene,
            hour: time.painted,
            shift: tilt,
            alive: alive,
            moonPhase: moonPhase,
          ),
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          wrap?.call(diorama) ?? diorama,
          if (alive) _SunHandle(scene: scene, time: time, size: box.biggest, home: home),
        ],
      );
    },
  );
}

class _SunHandle extends StatelessWidget {
  const _SunHandle({
    required this.scene,
    required this.time,
    required this.size,
    required this.home,
  });

  final SceneSpec scene;
  final SunTime time;
  final Size size;
  final bool home;

  void _move(DragUpdateDetails d) => time.push((d.primaryDelta ?? d.delta.dx) / (size.width * .8));

  @override
  Widget build(BuildContext context) {
    final horizon = SceneCache.get(scene, size).horizon;
    final still = Motion.reduced(context);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);
    void release([_]) => time.release(home: home, still: still);
    return ListenableBuilder(
      listenable: time,
      builder: (context, _) {
        final bodies = SkyBodies.at(time.painted, scene.air, size, horizon);
        final grip = bodies.main;
        return Semantics(
          container: true,
          slider: true,
          label: 'Time of day in the picture',
          value: time.label,
          increasedValue: time.day.label(time.day.later(time.clock)),
          decreasedValue: time.day.label(time.day.earlier(time.clock)),
          onIncrease: () => time.step(forwards: true, home: home),
          onDecrease: () => time.step(forwards: false, home: home),
          customSemanticsActions: {
            const CustomSemanticsAction(label: 'Later'): () =>
                time.step(forwards: true, home: home),
            const CustomSemanticsAction(label: 'Earlier'): () =>
                time.step(forwards: false, home: home),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragStart: (_) => time.grab(),
            onHorizontalDragUpdate: _move,
            onHorizontalDragEnd: release,
            onHorizontalDragCancel: () {
              if (time.held) release();
            },
            child: Stack(
              children: [
                Positioned.fill(
                  // When the sun hands over to the moon, the ring and the time
                  // change hands too. They are never both gone.
                  child: AnimatedSwitcher(
                    duration: Motion.base,
                    transitionBuilder: plainFade,
                    layoutBuilder: (now, before) =>
                        Stack(fit: StackFit.expand, children: [...before, ?now]),
                    child: RepaintBoundary(
                      key: ValueKey(bodies.sunRules),
                      child: CustomPaint(
                        painter: _HandlePainter(
                          time: time,
                          onSun: bodies.sunRules,
                          air: scene.air,
                          horizon: horizon,
                          scaler: scaler,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: grip.at.dx - 36,
                  top: grip.at.dy - 36,
                  width: 72,
                  height: 72,
                  child: RawGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    gestures: {
                      _Grip: GestureRecognizerFactoryWithHandlers<_Grip>(
                        _Grip.new,
                        (grip) => grip
                          ..onStart = ((_) => time.grab())
                          ..onUpdate = _move
                          ..onEnd = release
                          ..onCancel = () {
                            if (time.held) release();
                          },
                      ),
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Takes the sun the moment it is touched, before the page can start to
/// scroll.
class _Grip extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// Where the sun and the moon stand, and how much each is there.
class SkyBodies {
  const SkyBodies({required this.sun, required this.moon});

  factory SkyBodies.at(double hour, Air air, Size size, double horizon) {
    final light = Light.at(hour, air);
    // The moon leaves before the sun comes, so that there is one ring to hold
    // and not two.
    double up(double travel, double early) =>
        smoothstep(early - .05, early, travel) * smoothstep(1.05 - early, 1 - early, travel);
    return SkyBodies(
      sun: (at: light.body(size, horizon, sun: true), up: up(light.sunTravel, 0)),
      moon: (at: light.body(size, horizon, sun: false), up: up(light.moonTravel, .07)),
    );
  }

  final ({Offset at, double up}) sun;
  final ({Offset at, double up}) moon;

  /// Whichever rules the sky.
  ({Offset at, double up}) get main => sunRules ? sun : moon;

  bool get sunRules => sun.up >= moon.up;
}

class _HandlePainter extends CustomPainter {
  _HandlePainter({
    required this.time,
    required this.onSun,
    required this.air,
    required this.horizon,
    required this.scaler,
  }) : super(repaint: Listenable.merge([time, time.touch]));

  final SunTime time;

  /// Whether it holds the sun, or the moon.
  final bool onSun;
  final Air air;
  final double horizon;
  final TextScaler scaler;

  /// However little of the body is left, what it is held by can be seen and
  /// read.
  static const _least = .88;

  @override
  void paint(Canvas canvas, Size size) {
    final touch = Curves.easeOut.transform(time.touch.value);
    final bodies = SkyBodies.at(time.painted, air, size, horizon);
    final body = onSun ? bodies.sun : bodies.moon;
    if (touch > 0) _path(canvas, size, touch, body.at);
    // During the opening the sun comes up by itself; the handle joins it when
    // it has arrived.
    if (time.opening) return;
    _handle(canvas, size, body.at, body.up, touch);
  }

  void _handle(Canvas canvas, Size size, Offset at, double up, double touch) {
    final radius = 27 + 7 * touch, held = math.max(_least, up);
    // Seen through the mountain when it is behind one, so that the ring always
    // holds something.
    canvas.drawCircle(at, 17, Paint()..color = const Color(0xFFFFF6DC).withValues(alpha: .38 * up));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.6 + .6 * touch
      ..color = Colors.white.withValues(alpha: held * (.9 + .1 * touch));
    canvas.drawCircle(at, radius, pen);
    // Which way it goes. Not needed once it is moving.
    if (touch < 1) {
      pen
        ..strokeWidth = 2.2
        ..color = Colors.white.withValues(alpha: held * (1 - touch) * .9);
      for (final side in [-1.0, 1.0]) {
        final tip = at.translate(side * (radius + 10), 0);
        canvas.drawPath(
          Path()
            ..moveTo(tip.dx - side * 4, tip.dy - 5)
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(tip.dx - side * 4, tip.dy + 5),
          pen,
        );
      }
    }
    _plate(canvas, size, time.label, at.translate(0, radius + 9), held, strong: true);
  }

  /// The sun's way across the sky, with the hours it rises and sets.
  void _path(Canvas canvas, Size size, double touch, Offset held) {
    final way = Path();
    const steps = 48;
    final day = time.day;
    for (var i = 0; i <= steps; i++) {
      final hour = day.painted(day.rise + (day.set - day.rise) * .9999 * i / steps);
      final p = Light.at(hour, air).body(size, horizon, sun: true);
      i == 0 ? way.moveTo(p.dx, p.dy) : way.lineTo(p.dx, p.dy);
    }
    final metric = way.computeMetrics().first;
    final dot = Paint()..color = Colors.white.withValues(alpha: .7 * touch);
    for (var d = 0.0; d <= metric.length; d += 11) {
      final at = metric.getTangentForOffset(d)!.position;
      if ((at - held).distance > 38) canvas.drawCircle(at, 1.5, dot);
    }
    final ends = <(Tangent, DateTime)>[
      (metric.getTangentForOffset(0)!, day.times.sunrise),
      (metric.getTangentForOffset(metric.length)!, day.times.sunset),
    ];
    for (final (end, moment) in ends) {
      // It makes way for the ring and its time, and comes back as they leave.
      final away = (end.position - held).distance;
      final alpha = touch * .9 * smoothstep(104, 128, away);
      if (alpha <= .01) continue;
      _plate(
        canvas,
        size,
        day.label(moment.hour + moment.minute / 60),
        end.position.translate(0, 8),
        alpha,
      );
    }
  }

  void _plate(
    Canvas canvas,
    Size size,
    String text,
    Offset topCentre,
    double alpha, {
    bool strong = false,
  }) {
    final words = TextPainter(
      text: TextSpan(
        text: text,
        style: (strong ? Type.smallStrong : Type.caption).copyWith(
          color: Colors.white.withValues(alpha: alpha),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final w = words.width + 20, h = words.height + 9;
    final left = (topCentre.dx - w / 2).clamp(12.0, math.max<double>(12, size.width - w - 12));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(left, topCentre.dy, w, h), Radius.circular(h / 2)),
      Paint()..color = const Color(0xFF101B24).withValues(alpha: .46 * alpha),
    );
    words
      ..paint(canvas, Offset(left + 10, topCentre.dy + 4.5))
      ..dispose();
  }

  @override
  bool shouldRepaint(_HandlePainter old) =>
      old.time != time ||
      old.onSun != onSun ||
      old.air != air ||
      old.horizon != horizon ||
      old.scaler != scaler;
}
