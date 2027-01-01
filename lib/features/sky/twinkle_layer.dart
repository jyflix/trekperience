import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart';
import '../../domain/sky/turn.dart';
import 'sky_map.dart';
import 'sky_motion.dart';
import 'star_painter.dart';

/// The twenty or so brightest stars, each with its own light. Those that stand
/// low tremble, because their light comes through more air.
///
/// A layer by itself, so that the trembling does not redraw the whole sky.
class TwinkleLayer extends StatefulWidget {
  const TwinkleLayer({required this.motion, super.key});

  final SkyMotion motion;

  @override
  State<TwinkleLayer> createState() => _TwinkleLayerState();
}

class _TwinkleLayerState extends State<TwinkleLayer> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  late final Ticker _ticker = createTicker((now) {
    final seconds = now.inMicroseconds / 1e6;
    // Fifteen times a second is plenty for a shimmer.
    if (seconds - _time.value > 1 / 15 || seconds < _time.value) _time.value = seconds;
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = !Motion.reduced(context);
    if (on == _ticker.isActive) return;
    on ? _ticker.start() : _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size.infinite, painter: _TwinklePainter(widget.motion, _time)),
  );
}

class _TwinklePainter extends CustomPainter {
  _TwinklePainter(this.motion, this.time) : super(repaint: Listenable.merge([motion, time]));

  final SkyMotion motion;
  final ValueNotifier<double> time;

  static final _count = starMap.magnitudes.takeWhile((m) => m < StarBatch.ownLight).length;

  @override
  void paint(Canvas canvas, Size size) {
    final view = motion.view(size);
    final sky = motion.sky;
    final grow = math.pow(motion.zoom, .35).toDouble();
    for (var i = 0; i < _count; i++) {
      final magnitude = starMap.magnitudes[i];
      final seen = visible(magnitude, sky.faintest);
      if (seen < .02) continue;
      final ways = starMap.ways;
      final way = sky.stars((x: ways[i * 3], y: ways[i * 3 + 1], z: ways[i * 3 + 2]));
      final p = view.project(way);
      if (!view.shows(p, 20)) continue;
      final height = degrees(way.altitude);
      final low = smoothstep(38, 6, height);
      final t = time.value;
      final shimmer = t == 0
          ? 0.0
          : low *
                (math.sin(t * 7.1 + i * 1.7) * .5 +
                    math.sin(t * 11.3 + i * 2.9) * .3 +
                    math.sin(t * 4.3 + i * .7) * .2);
      paintShiner(
        canvas,
        p!,
        radius: starRadius(magnitude) * grow * (1 + .16 * shimmer),
        colour: starColour(starMap.colours[i]),
        // Near the ground the air takes most of it away.
        strength: seen * (1 + .3 * shimmer - .3 * low).clamp(0.0, 1.0) * smoothstep(-1, 7, height),
      );
    }
  }

  @override
  bool shouldRepaint(_TwinklePainter old) => old.motion != motion;
}
