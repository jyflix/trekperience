import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/milestone.dart';

/// Walks from the start of the road to where today is, and goes on from there
/// when that changes.
class RoadWalk extends StatefulWidget {
  const RoadWalk({required this.at, required this.builder, super.key});

  /// In stretches: 1.5 is halfway along the second one.
  final double at;
  final Widget Function(BuildContext context, Animation<double> walked) builder;

  @override
  State<RoadWalk> createState() => _RoadWalkState();
}

class _RoadWalkState extends State<RoadWalk> with SingleTickerProviderStateMixin {
  late final _walked = AnimationController.unbounded(vsync: this);
  bool _set = false;

  void _go(double to) {
    if (Motion.reduced(context)) {
      _walked.value = to;
      return;
    }
    final far = (to - _walked.value).abs();
    _walked.animateTo(
      to,
      duration: Duration(milliseconds: 700 + (far * 700).round()),
      curve: Motion.cross,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_set) return;
    _set = true;
    _go(widget.at);
  }

  @override
  void didUpdateWidget(RoadWalk old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) _go(widget.at);
  }

  @override
  void dispose() {
    _walked.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _walked);
}

/// One stretch of the road down the page: its stone, and beside it what
/// belongs to these days.
class RoadStretch extends StatelessWidget {
  const RoadStretch({
    required this.index,
    required this.walked,
    required this.icon,
    required this.done,
    required this.next,
    required this.child,
    this.dated = true,
    this.onTap,
    this.label,
    super.key,
  });

  final int index;
  final Animation<double> walked;
  final IconData icon;
  final bool done;

  /// The sun stands behind the stone of what to do now.
  final bool next;
  final Widget child;

  /// Whether the days on the road mean anything. Without a date nobody walks.
  final bool dated;
  final VoidCallback? onTap;
  final String? label;

  static const lane = 92.0;
  static const _stone = 46.0;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final body = CustomPaint(
      painter: _LanePainter(index, walked, c, next: next, dated: dated),
      child: Padding(
        padding: const EdgeInsets.only(right: Space.gutter),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: lane,
              child: Padding(
                padding: const EdgeInsets.only(top: 14, left: 23, right: 23),
                child: RoadStone(
                  cap: c.sun,
                  width: _stone,
                  unpainted: !done,
                  seed: index * 3 + 2,
                  onCap: done ? const Icon(Icons.check_rounded, color: StonePaint.ink) : null,
                  child: Icon(
                    icon,
                    size: 21,
                    color: done ? StonePaint.ink : (next ? c.ink : c.inkSoft),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 158),
                child: Padding(padding: const EdgeInsets.only(top: 14, bottom: 30), child: child),
              ),
            ),
          ],
        ),
      ),
    );
    return onTap == null ? body : Pressable(onTap: onTap, label: label, depth: .012, child: body);
  }
}

class _LanePainter extends CustomPainter {
  _LanePainter(this.index, this.walked, this.c, {required this.next, required this.dated})
    : super(repaint: walked);

  final int index;
  final Animation<double> walked;
  final Palette c;
  final bool next, dated;

  static const _mid = RoadStretch.lane / 2;

  static Offset _on(double u, double height) =>
      Offset(_mid + math.sin(u * math.pi * 2) * -17, u * height);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final road = Path()..moveTo(_mid, -1);
    for (var i = 1; i <= 40; i++) {
      final p = _on(i / 40, h);
      road.lineTo(p.dx, p.dy);
    }
    final foot = 14 + RoadStretch._stone * 1.34;

    if (next) {
      const sun = Offset(_mid + 17, 17);
      canvas
        ..drawCircle(
          sun,
          30,
          Paint()
            ..shader = RadialGradient(
              colors: [
                c.sun.withValues(alpha: c.night ? .30 : .42),
                c.sun.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: sun, radius: 30)),
        )
        ..drawCircle(sun, 13, Paint()..color = c.sun);
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final whole = road.computeMetrics().first;
    final at = walked.value - index;
    // The days of a stretch begin far enough below its stone to see who walks.
    double along(double share) => lerp(foot + 42, h - 4, clamp01(share)) / h;
    final done = !dated || at <= 0 ? 0.0 : whole.length * (at >= 1 ? 1 : along(at));
    line.color = Color.lerp(c.line, c.inkFaint, .35)!;
    for (var d = done + 6; d < whole.length; d += 11) {
      canvas.drawPath(whole.extractPath(d, math.min(d + 4, whole.length)), line);
    }
    if (done > 0) {
      canvas.drawPath(whole.extractPath(0, done), line..color = c.ink.withValues(alpha: .78));
    }

    final here = dated && at >= 0 && at < 1;
    if (!here) return;
    final p = _on(along(at), h);
    canvas.drawOval(
      Rect.fromCenter(center: p.translate(0, 1), width: 30, height: 7),
      Paint()..color = const Color(0xFF071219).withValues(alpha: c.night ? .5 : .16),
    );
    Landmarks.trekker(canvas, Light.at(10), p, 46, walked.value * 26);
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.c != c || old.next != next || old.dated != dated || old.index != index;
}
