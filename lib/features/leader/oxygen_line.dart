import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'health_rounds.dart';
import 'today_parts.dart';

/// Everyone's oxygen along one road, each as a stone at their number. Equal
/// numbers pile up like a cairn, so somebody far below the others stands alone.
class OxygenLine extends StatelessWidget {
  const OxygenLine({required this.people, super.key});

  /// Only people with a reading in this round.
  final List<Checkup> people;

  static const _stone = Size(34, 42);

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final values = [for (final one in people) one.now!.spo2]..sort();
    final middle = values[values.length ~/ 2];
    // Always wide enough that one point does not look like a cliff.
    final most = math.min(101, values.last + 3);
    final least = math.min(values.first - 3, most - 16);
    return Semantics(
      label: [
        'Oxygen in the group. Most are near $middle%',
        for (final one in people) '${one.person.name} ${one.now!.spo2}%',
      ].join(', '),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          const edge = 20.0;
          double x(num value) =>
              edge + (value - least) / (most - least) * (box.maxWidth - edge * 2);

          final placed = <({Checkup one, double x, int level})>[];
          for (final one in [...people]..sort((a, b) => a.now!.spo2.compareTo(b.now!.spo2))) {
            final here = x(one.now!.spo2);
            var level = 0;
            while (placed.any((p) => p.level == level && (p.x - here).abs() < _stone.width)) {
              level++;
            }
            placed.add((one: one, x: here, level: level));
          }
          final levels = placed.map((p) => p.level).reduce(math.max) + 1;
          final road = levels * (_stone.height + 2) + 24;
          return Reveal(
            duration: const Duration(milliseconds: 1500),
            curve: Curves.linear,
            builder: (context, t) => SizedBox(
              height: road + 30,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _Road(
                        least: least,
                        most: most,
                        x: x,
                        y: road,
                        ink: c.inkSoft,
                        line: c.line,
                      ),
                    ),
                  ),
                  for (final (i, spot) in placed.indexed)
                    _Dropped(
                      // One after the other, from the lowest number up.
                      t: (t * 1.5 - .5 * i / placed.length).clamp(0.0, 1.0),
                      left: spot.x - _stone.width / 2,
                      top: road - (spot.level + 1) * (_stone.height + 2),
                      child: RoadStone(
                        cap: spot.one.now!.needsAttention ? Palette.day.danger : Role.leader.cap,
                        width: _stone.width,
                        height: _stone.height,
                        planted: false,
                        seed: i,
                        onCap: spot.one.now!.needsAttention
                            ? const Icon(Icons.flag_rounded, color: Colors.white)
                            : null,
                        child: Text(
                          initialsOf(spot.one.person.name),
                          style: Type.label.copyWith(color: StonePaint.ink),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Dropped extends StatelessWidget {
  const _Dropped({required this.t, required this.left, required this.top, required this.child});

  final double t, left, top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fallen = Motion.ascend.transform(t);
    return Positioned(
      left: left,
      top: top - 90 * (1 - fallen),
      child: Opacity(opacity: (t * 3).clamp(0, 1), child: child),
    );
  }
}

class _Road extends CustomPainter {
  _Road({
    required this.least,
    required this.most,
    required this.x,
    required this.y,
    required this.ink,
    required this.line,
  });

  final int least, most;
  final double Function(num value) x;
  final double y;
  final Color ink, line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = ink
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    for (var value = (least / 5).ceil() * 5; value <= most && value <= 100; value += 5) {
      canvas.drawLine(
        Offset(x(value), y),
        Offset(x(value), y + 6),
        Paint()
          ..color = ink
          ..strokeWidth = 1.6,
      );
      final text = TextPainter(
        text: TextSpan(
          text: '$value%',
          style: Type.figure(14, weight: 560).copyWith(color: ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text
        ..paint(canvas, Offset(x(value) - text.width / 2, y + 11))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_Road old) =>
      old.least != least || old.most != most || old.y != y || old.ink != ink || old.line != line;
}
