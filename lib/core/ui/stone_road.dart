import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../scenery/noise.dart' show clamp01;
import '../theme/palette.dart';
import '../theme/type.dart';
import 'milestone.dart';
import 'snug_text.dart';

/// One stop on a [StoneRoad].
@immutable
class RoadStop {
  const RoadStop(
    this.label, {
    this.done = false,
    this.skipped = false,
    this.detail,
    this.icon,
    this.onTap,
  });

  final String label;
  final bool done;

  /// The road went past it, but it never happened. Its stone stays bare.
  final bool skipped;

  /// A few words under the label, such as "7 of 24".
  final String? detail;

  /// Stands on the face of the stone.
  final IconData? icon;
  final VoidCallback? onTap;
}

/// Steps in order, as milestones along a road: what is done is painted, and the
/// sun stands behind the one to do now.
///
/// For anything that moves through stages: getting trail-ready, preparing a
/// trip, an SOS being answered, an application being read. Three to five stops.
class StoneRoad extends StatefulWidget {
  const StoneRoad({required this.stops, this.at, this.cap, this.stone = 46, super.key})
    : assert(stops.length > 1, 'A road needs somewhere to go');

  final List<RoadStop> stops;

  /// The stop to do now. Defaults to the first one not done; when all are
  /// done, the road is walked to its end.
  final int? at;

  /// Paint for finished stones. Defaults to sun yellow.
  final Color? cap;

  /// Width of a stone.
  final double stone;

  @override
  State<StoneRoad> createState() => _StoneRoadState();
}

class _StoneRoadState extends State<StoneRoad> with SingleTickerProviderStateMixin {
  /// How far the road has been walked, in stops.
  late final _walked = AnimationController.unbounded(vsync: this, value: _goal);

  double get _goal {
    final next = widget.at ?? widget.stops.indexWhere((stop) => !stop.done && !stop.skipped);
    return (next < 0 ? widget.stops.length : next).toDouble();
  }

  @override
  void didUpdateWidget(StoneRoad old) {
    super.didUpdateWidget(old);
    final goal = _goal;
    if (goal == _walked.value && !_walked.isAnimating) return;
    Motion.reduced(context)
        ? _walked.value = goal
        : _walked.animateWith(
            SpringSimulation(
              SpringDescription.withDurationAndBounce(
                duration: const Duration(milliseconds: 900),
                bounce: .08,
              ),
              _walked.value,
              goal,
              _walked.velocity,
            ),
          );
  }

  @override
  void dispose() {
    _walked.dispose();
    super.dispose();
  }

  /// The road is not level. Positive is lower.
  static double _dip(double u) => math.sin(u * math.pi * 2 + .6) * 5 + math.sin(u * 9.4) * 2;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final cap = widget.cap ?? c.sun;
    final n = widget.stops.length;
    final tall = widget.stone * 1.39;
    return CustomPaint(
      painter: _RoadPainter(
        _walked,
        n,
        c,
        foot: 20 + tall - widget.stone * .1,
        stone: widget.stone,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, stop) in widget.stops.indexed)
            Expanded(
              child: _Stop(
                stop: stop,
                index: i,
                count: n,
                now: i == _goal.round() && !stop.done,
                cap: cap,
                width: widget.stone,
                top: 20 + _dip((i + .5) / n),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.stop,
    required this.index,
    required this.count,
    required this.now,
    required this.cap,
    required this.width,
    required this.top,
  });

  final RoadStop stop;
  final int index, count;
  final bool now;
  final Color cap;
  final double width, top;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final onCap = cap.computeLuminance() > .35 ? StonePaint.ink : Colors.white;
    final state = stop.done
        ? 'done'
        : stop.skipped
        ? 'skipped'
        : now
        ? 'next'
        : 'not yet';
    final stone = Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoadStone(
            cap: cap,
            width: width,
            unpainted: !stop.done,
            seed: index * 3 + 2,
            onCap: stop.done ? Icon(Icons.check_rounded, color: onCap) : null,
            child: stop.icon == null
                ? null
                : Icon(
                    stop.icon,
                    size: width * .46,
                    color: stop.done ? StonePaint.ink : (now ? c.ink : c.inkSoft),
                  ),
          ),
          // Stones follow the road; their names share one line.
          SizedBox(height: 17 - (top - 20)),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: SnugText(
                stop.label,
                lines: 2,
                align: TextAlign.center,
                style: Type.caption
                    .vary(weight: now ? 700 : 560)
                    .copyWith(color: stop.done || now ? c.ink : c.inkSoft),
              ),
            ),
          ),
          if (stop.detail case final detail?)
            Padding(
              padding: const EdgeInsets.fromLTRB(3, 1, 3, 0),
              child: Text(
                detail,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25),
                style: Type.caption.soft(context),
              ),
            ),
        ],
      ),
    );
    final label =
        '${stop.label}, $state${stop.detail == null ? '' : ', ${stop.detail}'}. '
        'Step ${index + 1} of $count';
    return stop.onTap == null
        ? Semantics(container: true, label: label, excludeSemantics: true, child: stone)
        : Pressable(onTap: stop.onTap, label: label, depth: .05, child: stone);
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.walked, this.stops, this.c, {required this.foot, required this.stone})
    : super(repaint: walked);

  final Animation<double> walked;
  final int stops;
  final Palette c;
  final double foot, stone;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    double y(double u) => foot + _StoneRoadState._dip(u);
    final road = Path()..moveTo(0, y(0));
    for (var i = 1; i <= 60; i++) {
      road.lineTo(w * i / 60, y(i / 60));
    }

    // The sun behind the stone that comes next. Past the last stop it has set.
    final at = walked.value;
    final u = (at + .5) / stops;
    final left = clamp01(stops - at);
    if (left > 0) {
      final sun = Offset(w * u + stone * .34, foot - stone * 1.18 + (1 - left) * 40 + 5);
      canvas
        ..drawCircle(
          sun,
          stone * .62,
          Paint()
            ..shader = RadialGradient(
              colors: [
                c.sun.withValues(alpha: (c.night ? .30 : .42) * left),
                c.sun.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: sun, radius: stone * .62)),
        )
        ..drawCircle(sun, stone * .26, Paint()..color = c.sun.withValues(alpha: left));
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final whole = road.computeMetrics().first;
    final done = whole.length * clamp01(u);
    line.color = c.line;
    for (var d = done + 7; d < whole.length; d += 11) {
      canvas.drawPath(whole.extractPath(d, math.min(d + 4, whole.length)), line);
    }
    canvas.drawPath(whole.extractPath(0, done), line..color = c.ink.withValues(alpha: .78));
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.c != c || old.stops != stops || old.foot != foot;
}
