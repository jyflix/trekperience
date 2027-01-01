import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';
import 'trip_stage.dart';
import 'walker_badge.dart';

/// The page's own ridge in front of a scene, with the days until a trip along
/// its edge: one dot for each that is left, a line for those that are over, and
/// the group walking up to today.
class DaysRidgePainter extends CustomPainter {
  DaysRidgePainter({
    required this.walked,
    required this.stage,
    required this.people,
    required this.light,
    required this.c,
    required this.open,
  }) : super(repaint: walked);

  /// 0 while the group is still off the screen, 1 when it stands at today.
  final Animation<double> walked;
  final TripStage stage;
  final int people;
  final Light light;
  final Palette c;

  /// 1 a ridge, 0 flat, as the header folds.
  final double open;

  static const _from = .055, _to = .885;

  /// How far the path is above the foot of the picture at either end.
  static const low = 106.0, high = 158.0;

  double _edge(Size size, double x) {
    final u = x / size.width;
    final climb = smoothstep(-.1, 1.02, u) * .8 + u * .2;
    final rough = math.sin(u * 9 + 1.3) * 3.4 + math.sin(u * 23) * 1.3;
    final crest = u > _to ? (u - _to) * 90 : 0;
    return size.height - lerp(0, lerp(low, high, climb) + rough - crest, open);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Path()..moveTo(-1, _edge(size, 0));
    for (var x = 0.0; x <= size.width + 6; x += 5) {
      edge.lineTo(x, _edge(size, x));
    }
    canvas.drawPath(
      edge
        ..lineTo(size.width + 6, size.height + 2)
        ..lineTo(-1, size.height + 2)
        ..close(),
      Paint()..color = c.ground,
    );
    final seen = clamp01(open * 2.4 - 1.4);
    if (seen == 0) return;
    if (seen < 1) canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, seen));
    _way(canvas, size);
    _flag(canvas, size);
    _group(canvas, size);
    if (seen < 1) canvas.restore();
  }

  double get _here => lerp(_from, _to, stage.share);

  void _way(Canvas canvas, Size size) {
    final x = size.width * lerp(-.1, _here, walked.value);
    final line = Path()..moveTo(0, _edge(size, 0) + 6);
    for (var at = 4.0; at < x; at += 4) {
      line.lineTo(at, _edge(size, at) + 6);
    }
    if (x > 4) {
      canvas.drawPath(
        line,
        Paint()
          ..color = c.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    // A dot a day. Past two months the days run together, so it is one a week.
    final dots = stage.ahead <= 60 ? stage.ahead : (stage.ahead / 7).ceil();
    if (dots == 0) return;
    final from = size.width * _here, to = size.width * _to;
    canvas.drawPoints(
      ui.PointMode.points,
      [
        for (var i = 1; i <= dots; i++)
          if (lerp(from, to, i / dots) case final at when at > x + 2)
            Offset(at, _edge(size, at) + 6),
      ],
      Paint()
        ..color = c.ink
        ..strokeWidth = math.min(4.4, (to - from) / dots * .55)
        ..strokeCap = StrokeCap.round,
    );
  }

  void _flag(Canvas canvas, Size size) {
    final x = size.width * _to + 9;
    final foot = Offset(x, _edge(size, x) + 2);
    canvas
      ..drawLine(
        foot,
        foot.translate(0, -40),
        Paint()
          ..color = light.shaded(Matter.wood)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      )
      ..drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy - 40)
          ..lineTo(foot.dx + 21, foot.dy - 33)
          ..lineTo(foot.dx, foot.dy - 25)
          ..close(),
        Paint()..color = light.lit(const Color(0xFFCF3040)),
      );
  }

  void _group(Canvas canvas, Size size) {
    const tall = 38.0, gap = 19.0;
    final count = math.min(people, 6);
    final lead = lerp(-20, math.max(size.width * _here, 22 + (count - 1) * gap), walked.value);
    for (var i = count - 1; i >= 0; i--) {
      // They keep their distance on the way in and close up when they stop.
      final x = lead - i * gap * lerp(1.5, 1, walked.value);
      Landmarks.trekker(
        canvas,
        light,
        Offset(x, _edge(size, x) + 2),
        tall,
        x * .2,
        jacket: jacketOf(i),
      );
    }
  }

  @override
  bool shouldRepaint(DaysRidgePainter old) =>
      old.walked != walked ||
      old.stage != stage ||
      old.people != people ||
      old.light != light ||
      old.c != c ||
      old.open != open;
}
