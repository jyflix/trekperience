import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';

/// The paper a pass is printed on: cut like a ticket, with a stub to tear off,
/// and the contour lines of a mountain worked into it that only show where
/// light falls.
class TicketPaper extends StatelessWidget {
  const TicketPaper({
    required this.stub,
    required this.light,
    required this.child,
    this.seed = 1,
    super.key,
  });

  /// Height of the part below the perforation.
  final double stub;

  /// Where the light falls: 0 on the left edge, 1 on the right. Outside that it
  /// misses the ticket.
  final ValueListenable<double> light;

  /// Each trek has contour lines of its own.
  final int seed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ClipPath(
      clipper: TicketClipper(stub),
      child: ColoredBox(
        color: c.surface,
        child: CustomPaint(
          painter: _FoilPainter(seed: seed, light: light, c: c),
          foregroundPainter: _CutPainter(stub: stub, hole: c.ground, edge: c.line),
          child: child,
        ),
      ),
    );
  }
}

/// Rounded corners, and a bite out of each side where the stub begins.
class TicketClipper extends CustomClipper<Path> {
  const TicketClipper(this.stub);

  final double stub;

  static const corner = 24.0;
  static const bite = 11.0;

  static Path outline(Size size, double stub) {
    final w = size.width, h = size.height, tear = h - stub;
    const r = Radius.circular(corner), b = Radius.circular(bite);
    return Path()
      ..moveTo(corner, 0)
      ..lineTo(w - corner, 0)
      ..arcToPoint(Offset(w, corner), radius: r)
      ..lineTo(w, tear - bite)
      ..arcToPoint(Offset(w, tear + bite), radius: b, clockwise: false)
      ..lineTo(w, h - corner)
      ..arcToPoint(Offset(w - corner, h), radius: r)
      ..lineTo(corner, h)
      ..arcToPoint(Offset(0, h - corner), radius: r)
      ..lineTo(0, tear + bite)
      ..arcToPoint(Offset(0, tear - bite), radius: b, clockwise: false)
      ..lineTo(0, corner)
      ..arcToPoint(const Offset(corner, 0), radius: r)
      ..close();
  }

  @override
  Path getClip(Size size) => outline(size, stub);

  @override
  bool shouldReclip(TicketClipper old) => old.stub != stub;
}

/// The contour lines. Faint like a watermark, and gold where the light is.
class _FoilPainter extends CustomPainter {
  _FoilPainter({required this.seed, required this.light, required this.c}) : super(repaint: light);

  final int seed;
  final ValueListenable<double> light;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = ContourLines.of(seed, size);
    final pen = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    canvas.drawRawPoints(
      ui.PointMode.lines,
      lines,
      pen..color = c.ink.withValues(alpha: c.night ? .05 : .045),
    );

    final at = light.value;
    if (at > -.45 && at < 1.45) {
      final x = at * size.width;
      pen
        ..strokeWidth = 1.3
        ..shader = ui.Gradient.linear(
          Offset(x - size.width * .42, 0),
          Offset(x + size.width * .42, size.width * .3),
          [
            c.sun.withValues(alpha: 0),
            c.sun.withValues(alpha: c.night ? .75 : .95),
            c.sun.withValues(alpha: 0),
          ],
          const [0, .5, 1],
        );
      canvas.drawRawPoints(ui.PointMode.lines, lines, pen);
    }
  }

  @override
  bool shouldRepaint(_FoilPainter old) => old.seed != seed || old.c != c || old.light != light;
}

/// The holes along which the stub tears off, and the cut edge of the paper.
class _CutPainter extends CustomPainter {
  const _CutPainter({required this.stub, required this.hole, required this.edge});

  final double stub;
  final Color hole;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      TicketClipper.outline(size, stub),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    const from = TicketClipper.bite + 9, gap = 9.0;
    final count = ((size.width - from * 2) / gap).floor();
    final step = (size.width - from * 2) / count;
    final y = size.height - stub;
    final holes = [for (var i = 0; i <= count; i++) Offset(from + i * step, y)];
    canvas
      ..drawPoints(
        ui.PointMode.points,
        holes,
        Paint()
          ..color = edge
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round,
      )
      ..drawPoints(
        ui.PointMode.points,
        holes,
        Paint()
          ..color = hole
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(_CutPainter old) => old.stub != stub || old.hole != hole || old.edge != edge;
}

/// The same light where it falls on a printed picture.
class TicketSheen extends CustomPainter {
  TicketSheen(this.light) : super(repaint: light);

  final ValueListenable<double> light;

  @override
  void paint(Canvas canvas, Size size) {
    final at = light.value;
    if (at <= -.3 || at >= 1.3) return;
    final x = at * size.width;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(x - size.width * .30, 0),
          Offset(x + size.width * .30, size.width * .22),
          const [Color(0x00FFFFFF), Color(0x2EFFFFFF), Color(0x00FFFFFF)],
          const [0, .5, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(TicketSheen old) => old.light != light;
}

/// Contour lines of an invented hill, as loose segments ready to draw.
abstract final class ContourLines {
  static final _made = <(int, int, int), Float32List>{};

  static Float32List of(int seed, Size size) {
    final key = (seed, size.width.round(), size.height.round());
    if (_made[key] case final lines?) return lines;
    if (_made.length > 5) _made.clear();
    return _made[key] = _trace(seed, size);
  }

  static const _cell = 7.0;
  static const _levels = 13;

  /// Marching squares over a few soft hills.
  static Float32List _trace(int seed, Size size) {
    final n = Noise(seed * 31 + 5);
    final hills = [
      for (var i = 0; i < 5; i++)
        (
          x: n.range(.05, .95),
          y: i / 4 * .9 + n.range(0, .12),
          wide: n.range(.26, .46),
          tall: n.range(.22, .36),
          up: i == 3 ? 1.0 : n.range(.45, .85),
        ),
    ];
    final cols = (size.width / _cell).ceil(), rows = (size.height / _cell).ceil();
    double height(int col, int row) {
      final x = col * _cell / size.width, y = row * _cell / size.height;
      var h = .10 * n.at(x * 5 + y * 3 + 11) + .05 * n.at(x * 11 - y * 7 + 60);
      for (final hill in hills) {
        final dx = (x - hill.x) / hill.wide, dy = (y - hill.y) / hill.tall;
        h += hill.up * math.exp(-(dx * dx + dy * dy) * 1.6);
      }
      return h;
    }

    final field = [
      for (var row = 0; row <= rows; row++)
        [for (var col = 0; col <= cols; col++) height(col, row)],
    ];
    final points = <double>[];
    for (var level = 1; level <= _levels; level++) {
      final at = level * .095;
      for (var row = 0; row < rows; row++) {
        for (var col = 0; col < cols; col++) {
          _cross(points, at, col, row, [
            field[row][col],
            field[row][col + 1],
            field[row + 1][col + 1],
            field[row + 1][col],
          ]);
        }
      }
    }
    return Float32List.fromList(points);
  }

  /// Adds the line along which one cell crosses [at]. Its corners run clockwise
  /// from the top left.
  static void _cross(List<double> out, double at, int col, int row, List<double> corner) {
    const dx = [0, 1, 1, 0], dy = [0, 0, 1, 1];
    final hits = <double>[];
    for (var i = 0; i < 4; i++) {
      final a = corner[i], b = corner[(i + 1) % 4];
      if ((a < at) == (b < at)) continue;
      final t = (at - a) / (b - a);
      hits
        ..add((col + lerp(dx[i].toDouble(), dx[(i + 1) % 4].toDouble(), t)) * _cell)
        ..add((row + lerp(dy[i].toDouble(), dy[(i + 1) % 4].toDouble(), t)) * _cell);
    }
    if (hits.length >= 4) out.addAll(hits);
  }
}
