import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show Image, TileMode, VertexMode, Vertices;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;

/// Paper on its way from one side of a book to the other.
///
/// The sheet hangs on the spine at x = 0. Each strip of it has its own angle,
/// flat to the right at 0 and flat to the left at pi, and the free edge runs
/// ahead of the spine, so the sheet bends the way paper does. The strips are
/// strung together in space and drawn with some perspective.
class BentPage {
  BentPage({required this.size, required this.view, this.stiffness = 0});

  final Size size;

  /// Where the eye is above the book, measured from the top of the spine.
  final Offset view;

  /// 1 for a board that does not bend at all.
  final double stiffness;

  static const _cols = 26, _rows = 6;

  /// How far the free edge runs ahead.
  double get _lead => .62 * (1 - stiffness);

  double get _eye => size.width * 4.4;

  double _angle(double s, double t) =>
      math.pi * smoothstep(0, 1, clamp01(t * (1 + _lead) - _lead * (1 - s)));

  /// Share of the turn for the row at [v], 0 to 1 from top to bottom. The
  /// corner that is [pulled] down or up leads the rest.
  double _rowTurn(double t, double v, double pulled) =>
      clamp01(t + (v - .5) * pulled * (1 - stiffness) * .17 * math.sin(math.pi * clamp01(t)));

  Offset _project(double x, double y, double z) =>
      view + (Offset(x, y) - view) * (_eye / (_eye - z));

  /// Where the free edge is, halfway down, when the sheet is [t] of the way.
  double edgeAt(double t) {
    var x = 0.0, z = 0.0;
    final ds = size.width / _cols;
    for (var i = 0; i < _cols; i++) {
      final a = _angle((i + .5) / _cols, t);
      x += math.cos(a) * ds;
      z += math.sin(a) * ds;
    }
    return _project(x, size.height / 2, z).dx;
  }

  /// The turn that brings the free edge to [x], so paper stays under a finger.
  double turnFor(double x) {
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 14; i++) {
      final mid = (low + high) / 2;
      edgeAt(mid) > x ? low = mid : high = mid;
    }
    return (low + high) / 2;
  }

  /// The sheet at [t] of its way, as a grid of points.
  BentSheet sheetAt(double t, {double pulled = 0}) {
    final points = <List<Offset>>[];
    final ds = size.width / _cols;
    for (var r = 0; r <= _rows; r++) {
      final v = r / _rows;
      final turn = _rowTurn(t, v, pulled);
      var x = 0.0, z = 0.0;
      final row = <Offset>[_project(0, size.height * v, 0)];
      for (var i = 0; i < _cols; i++) {
        final a = _angle((i + .5) / _cols, turn);
        x += math.cos(a) * ds;
        z += math.sin(a) * ds;
        row.add(_project(x, size.height * v, z));
      }
      points.add(row);
    }
    final light = Float32List(_cols + 1);
    for (var i = 0; i <= _cols; i++) {
      light[i] = _angle(i / _cols, t);
    }
    return BentSheet._(points, light, size);
  }
}

/// One moment of a [BentPage], ready to paint.
class BentSheet {
  const BentSheet._(this._points, this._angles, this.size);

  final List<List<Offset>> _points;
  final Float32List _angles;
  final Size size;

  /// The outline, for its shadow.
  Path get outline {
    final path = Path()..addPolygon([..._points.first, ..._points.last.reversed], true);
    return path;
  }

  /// Draws both sides. Each picture is [density] times the size of the page,
  /// and has an empty border of [margin] so that its edges come out smooth.
  void paint(
    Canvas canvas, {
    required ui.Image front,
    required ui.Image back,
    required double density,
    required double margin,
  }) {
    final mid = _points[_points.length ~/ 2];
    // From the spine out, which is also from the bottom up.
    final fronts = <int>[], backs = <int>[];
    for (var i = 0; i < mid.length - 1; i++) {
      (mid[i + 1].dx >= mid[i].dx ? fronts : backs).add(i);
    }
    _side(canvas, fronts, front, density, margin, isBack: false);
    _side(canvas, backs, back, density, margin, isBack: true);
  }

  void _side(
    Canvas canvas,
    List<int> cols,
    ui.Image image,
    double density,
    double margin, {
    required bool isBack,
  }) {
    if (cols.isEmpty) return;
    final rows = _points.length, across = _points.first.length;
    final positions = Float32List(rows * across * 2);
    final texture = Float32List(rows * across * 2);
    final colors = Int32List(rows * across);
    // Stretched to take in the empty border of the picture.
    final wide = size.width + margin * 2, tall = size.height + margin * 2;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < across; c++) {
        final k = r * across + c;
        final s = c / (across - 1), v = r / (rows - 1);
        final at = _grown(r, c, margin);
        positions[k * 2] = at.dx;
        positions[k * 2 + 1] = at.dy;
        texture[k * 2] = (isBack ? 1 - s : s) * wide * density;
        texture[k * 2 + 1] = v * tall * density;
        final glow = (_light(_angles[c], isBack) * 255).round();
        colors[k] = 0xFF000000 | glow << 16 | glow << 8 | glow;
      }
    }
    final indices = Uint16List(cols.length * (rows - 1) * 6);
    var n = 0;
    for (final c in cols) {
      for (var r = 0; r < rows - 1; r++) {
        final a = r * across + c, b = a + 1, d = a + across, e = d + 1;
        for (final corner in [a, b, d, b, e, d]) {
          indices[n++] = corner;
        }
      }
    }
    final sheet = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      colors: colors,
      indices: indices,
    );
    canvas.drawVertices(
      sheet,
      BlendMode.modulate,
      Paint()
        ..shader = ImageShader(
          image,
          ui.TileMode.clamp,
          ui.TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        ),
    );
    sheet.dispose();
  }

  /// A grid point moved out a little at the border, for the empty margin.
  Offset _grown(int r, int c, double margin) {
    final row = _points[r];
    var at = row[c];
    Offset outward(Offset from, Offset to) {
      final d = to - from;
      return d.distance < .01 ? Offset.zero : d / d.distance * margin;
    }

    if (c == 0) at += outward(row[1], row[0]);
    if (c == row.length - 1) at += outward(row[c - 1], row[c]);
    if (r == 0) at += outward(_points[1][c], _points[0][c]);
    if (r == _points.length - 1) at += outward(_points[r - 1][c], _points[r][c]);
    return at;
  }

  /// Light comes from the upper left, in front of the page.
  static double _light(double angle, bool isBack) {
    final nx = isBack ? math.sin(angle) : -math.sin(angle);
    final nz = isBack ? -math.cos(angle) : math.cos(angle);
    final facing = clamp01((nx * -.3 + nz * .954) / .954);
    return lerp(.56, 1, facing);
  }
}
