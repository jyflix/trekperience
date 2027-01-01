import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/domain.dart';
import 'ring_shape.dart';
import 'today_parts.dart';

/// The group standing in a ring, the way a leader calls them together.
///
/// Whoever has not been seen is bare stone and stands a step outside. Seen,
/// they step in, their cap is painted and the ring closes between neighbours.
/// When the count is over, those who are [gathered] come to the middle and grow.
class HeadRing extends StatefulWidget {
  const HeadRing({
    required this.people,
    required this.seen,
    required this.height,
    required this.middle,
    this.onTap,
    this.gathered = false,
    this.numbered = false,
    this.closed = false,
    super.key,
  });

  final List<Participant> people;

  /// Ids of those who have been seen.
  final Set<String> seen;

  /// How much there is to fill. The ring takes more when the group needs it.
  final double height;

  /// What stands inside while nobody is gathered there, given its room.
  final Widget Function(Size room) middle;

  /// Null when the stones themselves are not for tapping.
  final ValueChanged<Participant>? onTap;

  final bool gathered;

  /// Shows places instead of names, for counting without looking anybody up.
  final bool numbered;

  /// Everyone is in and noted: light runs once round the ring.
  final bool closed;

  @override
  State<HeadRing> createState() => _HeadRingState();
}

class _HeadRingState extends State<HeadRing> with TickerProviderStateMixin {
  final _steps = <String, AnimationController>{};

  /// How far somebody has come from the ring to the middle, 0 to 1.
  final _pulls = <String, AnimationController>{};

  /// Who was called to the middle. They keep their places there when one of
  /// them is found and goes back to the ring.
  late List<String> _called = _away;
  late final _close = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _close.value = widget.closed ? 1 : 0;
  }

  List<String> get _away => [
    for (final person in widget.people)
      if (!widget.seen.contains(person.id)) person.id,
  ];

  bool _isPulled(HeadRing ring, Participant person) =>
      ring.gathered && !ring.seen.contains(person.id);

  AnimationController _pullOf(Participant person) => _pulls.putIfAbsent(
    person.id,
    () => AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: _isPulled(widget, person) ? 1 : 0,
    ),
  );

  AnimationController _stepOf(Participant person) => _steps.putIfAbsent(
    person.id,
    () =>
        AnimationController.unbounded(vsync: this, value: widget.seen.contains(person.id) ? 1 : 0),
  );

  @override
  void didUpdateWidget(HeadRing old) {
    super.didUpdateWidget(old);
    final still = Motion.reduced(context);
    if (widget.gathered && !old.gathered) _called = _away;
    for (final person in widget.people) {
      final pulled = _isPulled(widget, person);
      if (pulled != _isPulled(old, person)) {
        final pull = _pullOf(person);
        if (still) {
          pull.value = pulled ? 1 : 0;
        } else {
          pulled ? pull.forward() : pull.reverse();
        }
      }
      final to = widget.seen.contains(person.id) ? 1.0 : 0.0;
      if (old.seen.contains(person.id) == (to == 1)) continue;
      final step = _stepOf(person);
      still
          ? step.value = to
          : step.animateWith(SpringSimulation(Motion.give, step.value, to, step.velocity));
    }
    if (old.closed != widget.closed) {
      still || !widget.closed ? _close.value = widget.closed ? 1 : 0 : _close.forward(from: 0);
    }
  }

  @override
  void dispose() {
    for (final controller in [..._steps.values, ..._pulls.values]) {
      controller.dispose();
    }
    _close.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.15;
    return LayoutBuilder(
      builder: (context, box) {
        final shape = RingShape(
          width: box.maxWidth,
          height: widget.height,
          count: widget.people.length,
          spot: large ? const Size(74, 86) : const Size(66, 80),
        );
        return SizedBox(
          height: shape.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _RingPainter(
                      shape: shape,
                      steps: [for (final person in widget.people) _stepOf(person)],
                      close: _close,
                      line: c.line,
                      lit: c.night ? c.good : Role.leader.cap,
                      sun: c.sun,
                    ),
                  ),
                ),
              ),
              Center(
                child: AnimatedSwitcher(
                  duration: Motion.base,
                  transitionBuilder: plainFade,
                  child: widget.gathered && _away.isNotEmpty
                      ? const SizedBox.shrink()
                      : widget.middle(shape.inner),
                ),
              ),
              // Those in the middle lie over the ring they came from.
              for (final called in [false, true])
                for (final (i, person) in widget.people.indexed)
                  if (_called.contains(person.id) == called) _place(shape, i, person),
            ],
          ),
        );
      },
    );
  }

  Widget _place(RingShape shape, int i, Participant person) {
    final step = _stepOf(person), pull = _pullOf(person);
    final order = _called.indexOf(person.id);
    final seen = widget.seen.contains(person.id);
    final (middle, grown) = order < 0 ? (Offset.zero, 1.0) : shape.gathered(order, _called.length);
    final onTap = widget.onTap;
    final stone = _PersonStone(
      name: person.name.split(' ').first,
      initials: widget.numbered ? '${i + 1}' : initialsOf(person.name),
      seen: seen,
      seed: i,
      size: shape.size,
      named: !widget.numbered,
    );
    return AnimatedBuilder(
      key: ValueKey(person.id),
      animation: Listenable.merge([step, pull]),
      builder: (context, child) {
        final t = order < 0 ? 0.0 : Motion.cross.transform(pull.value);
        final out = shape.out(i) * (9 * (1 - step.value));
        final at = Offset.lerp(shape.at(i) + out, middle, t)!;
        final grow = (.9 + .1 * step.value) * (1 + (grown - 1) * t);
        return Positioned(
          left: at.dx - shape.spot.width / 2,
          top: at.dy - shape.spot.height / 2,
          width: shape.spot.width,
          height: shape.spot.height,
          child: Transform.scale(scale: grow, child: child),
        );
      },
      child: onTap == null
          ? ExcludeSemantics(excluding: widget.numbered, child: stone)
          : Pressable(
              onTap: () => onTap(person),
              depth: .08,
              selected: seen,
              label: '${person.name}, ${seen ? 'seen' : 'not seen yet'}',
              child: stone,
            ),
    );
  }
}

class _PersonStone extends StatelessWidget {
  const _PersonStone({
    required this.name,
    required this.initials,
    required this.seen,
    required this.seed,
    required this.size,
    required this.named,
  });

  final String name, initials;
  final bool seen, named;
  final int seed;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      RoadStone(
        cap: Role.leader.cap,
        unpainted: !seen,
        width: 44 * size,
        height: 54 * size,
        planted: false,
        seed: seed,
        onCap: seen ? const Icon(Icons.check_rounded, color: Colors.white) : null,
        child: Text(
          initials,
          textScaler: TextScaler.linear(size),
          style: Type.label.copyWith(
            color: !seen && context.palette.night ? const Color(0xFFD5DEE3) : StonePaint.ink,
          ),
        ),
      ),
      if (named) ...[
        const SizedBox(height: 3),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          // On a patch of the page, or the ring would strike the name out.
          child: DecoratedBox(
            decoration: BoxDecoration(color: context.palette.ground, borderRadius: Corners.tagAll),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SnugText(
                name,
                align: TextAlign.center,
                style: Type.caption.copyWith(color: context.palette.ink),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.shape,
    required this.steps,
    required this.close,
    required this.line,
    required this.lit,
    required this.sun,
  }) : super(repaint: Listenable.merge([...steps, close]));

  final RingShape shape;
  final List<Animation<double>> steps;
  final Animation<double> close;
  final Color line, lit, sun;

  Path _arc(double from, double to) {
    final path = Path();
    final pieces = ((to - from).abs() * 20).ceil();
    for (var i = 0; i <= pieces; i++) {
      final p = shape.point(from + (to - from) * i / pieces);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      _arc(0, math.pi)..addPath(_arc(math.pi, math.pi * 2), Offset.zero),
      pen
        ..color = line
        ..strokeWidth = 3,
    );
    pen
      ..color = lit
      ..strokeWidth = 7;
    final n = steps.length;
    for (var i = 0; i < n && n > 1; i++) {
      final a = clamp01(steps[i].value), b = clamp01(steps[(i + 1) % n].value);
      final held = math.min(a, b);
      if (held <= .02) continue;
      // Hands reach out from both sides and meet half way.
      final from = shape.angle(i), to = shape.angle(i + 1), half = (to - from) / 2 * held;
      canvas
        ..drawPath(_arc(from, from + half), pen)
        ..drawPath(_arc(to - half, to), pen);
    }
    final t = close.value;
    if (t > 0 && t < 1) {
      final head = Curves.easeInOutCubic.transform(t) * math.pi * 2;
      canvas.drawPath(
        _arc(math.max(0, head - 1.5 * math.sin(t * math.pi)), head),
        pen
          ..color = sun
          ..strokeWidth = 9,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.shape.height != shape.height ||
      old.shape.width != shape.width ||
      old.steps.length != steps.length ||
      old.line != line;
}
