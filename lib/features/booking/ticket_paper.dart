import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import '../../core/scenery/plates.dart';
import '../../core/theme/palette.dart';

/// The paper a pass is printed on: cut like a ticket, with a stub to tear off,
/// and the contour lines of a mountain worked into it that only show where
/// light falls.
class TicketPaper extends StatefulWidget {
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
  State<TicketPaper> createState() => _TicketPaperState();
}

class _TicketPaperState extends State<TicketPaper> {
  final _plates = Plates();

  @override
  void dispose() {
    _plates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ClipPath(
      clipper: TicketClipper(widget.stub),
      child: ColoredBox(
        color: c.surface,
        child: CustomPaint(
          painter: _FoilPainter(
            seed: widget.seed,
            light: widget.light,
            c: c,
            plates: _plates,
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
          ),
          foregroundPainter: _CutPainter(stub: widget.stub, hole: c.ground, edge: c.line),
          child: widget.child,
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
///
/// There are thousands of little lines, so they are one sheet, white on nothing,
/// that takes on its colours as it is laid down.
class _FoilPainter extends CustomPainter {
  _FoilPainter({
    required this.seed,
    required this.light,
    required this.c,
    required this.plates,
    required this.pixelRatio,
  }) : super(repaint: light);

  final int seed;
  final ValueListenable<double> light;
  final Palette c;
  final Plates plates;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    plates.turnTo((seed, size), pixelRatio);
    final sheet = plates.of(
      'lines',
      Offset.zero & size,
      (canvas) => canvas.drawRawPoints(
        ui.PointMode.lines,
        ContourLines.trace(seed, size),
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..strokeWidth = 1.15
          ..strokeCap = StrokeCap.round,
      ),
    );

    final faint = c.ink.withValues(alpha: c.night ? .05 : .045);
    final gold = Color.alphaBlend(c.sun.withValues(alpha: c.night ? .6 : .85), faint);
    final colors = [faint, faint, gold, faint, faint];
    // The light comes at a slant, and reaches as far to the left as to the right.
    final w = size.width, h = size.height;
    List<Offset> across(double y) {
      final middle = (light.value + .05) * w - y * .36, reach = w * .47;
      return [
        Offset(math.min(0, middle - reach), y),
        Offset(middle - reach, y),
        Offset(middle, y),
        Offset(middle + reach, y),
        Offset(math.max(w, middle + reach), y),
      ];
    }

    final corners = [...across(0), ...across(h)];
    final scale = sheet.to.width / sheet.from.width;
    canvas.drawVertices(
      ui.Vertices(
        VertexMode.triangles,
        corners,
        textureCoordinates: corners,
        colors: [...colors, ...colors],
        indices: [
          for (var i = 0; i < 4; i++) ...[i, i + 1, i + 5, i + 1, i + 6, i + 5],
        ],
      ),
      BlendMode.modulate,
      Paint()
        ..shader = ui.ImageShader(
          sheet.image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.diagonal3Values(scale, scale, 1).storage,
          filterQuality: FilterQuality.low,
        ),
    );
  }

  @override
  bool shouldRepaint(_FoilPainter old) =>
      old.seed != seed || old.c != c || old.light != light || old.pixelRatio != pixelRatio;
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
  static const _cell = 7.0;
  static const _levels = 13;

  /// Marching squares over a few soft hills.
  static Float32List trace(int seed, Size size) {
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
