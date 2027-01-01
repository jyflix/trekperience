import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';
import '../../domain/models/trek.dart';
import 'route_sketch.dart';

/// A lake on the sketch.
typedef Lake = ({Offset at, double radius, double height, Path shore});

/// A line of one height across the land.
typedef Contour = ({double height, List<Offset> line, bool closed});

/// The land around a route, guessed from the only heights that are known:
/// those of the trail.
///
/// On the trail the ground is as high as the trail. Away from it the land
/// rises where the trail is low, as the sides of a valley do, and falls where
/// it is high, as the sides of a mountain do.
class RouteLand {
  RouteLand(RouteSketch sketch, Trek trek, {Rect? bounds})
    : this._(sketch, trek, bounds ?? sketch.bounds, _cellFor(bounds ?? sketch.bounds));

  RouteLand._(this.sketch, this.trek, this.bounds, this.cell)
    : cols = (bounds.width / cell).ceil() + 1,
      rows = (bounds.height / cell).ceil() + 1 {
    _raise();
    _fillLakes();
    _runStreams();
  }

  final RouteSketch sketch;
  final Trek trek;

  /// How far the land goes. From afar it has to fill the whole view.
  final Rect bounds;

  /// Distance between two points of the grid.
  final double cell;

  /// Ten, unless that made more points than one set of triangles can name.
  static double _cellFor(Rect bounds) =>
      math.max(10, math.sqrt(bounds.width * bounds.height / 50000));

  final int cols;
  final int rows;

  /// Height at each point of the grid, row by row.
  late final Float64List heights;

  /// How far each point is from the trail.
  late final Float64List _off;
  late final double low;
  late final double high;
  final lakes = <Lake>[];
  final streams = <Path>[];

  Offset get _origin => bounds.topLeft;

  Offset point(int col, int row) => _origin + Offset(col * cell, row * cell);

  double _h(int col, int row) => heights[row * cols + col];

  /// Height at any point of the paper.
  double heightAt(Offset p) => _read(heights, p);

  /// Distance from the trail at any point of the paper.
  double awayAt(Offset p) => _read(_off, p);

  double _read(Float64List grid, Offset p) {
    final x = ((p.dx - _origin.dx) / cell).clamp(0.0, cols - 1.001);
    final y = ((p.dy - _origin.dy) / cell).clamp(0.0, rows - 1.001);
    final c = x.floor(), r = y.floor();
    final u = x - c, v = y - r;
    double g(int c, int r) => grid[r * cols + c];
    return lerp(lerp(g(c, r), g(c + 1, r), u), lerp(g(c, r + 1), g(c + 1, r + 1), u), v);
  }

  /// -1 when the sea is to the left of someone walking up the page, 1 to the
  /// right, 0 when there is none.
  late final double sea = () {
    final scene = trek.scene;
    final isByTheSea =
        scene.land == Landform.coast ||
        scene.landmarks.contains(Landmark.sea) ||
        trek.waypoints.any((stop) => stop.kind == WaypointKind.beach);
    if (!isByTheSea) return 0.0;
    // The mainland treks look west over the sea, the islands' trail east.
    final west = trek.region == TrekRegion.islands ? -1.0 : 1.0;
    final goesNorth = trek.high.lat >= trek.base.lat;
    return goesNorth ? -west : west;
  }();

  void _raise() {
    // Plain numbers in rows: this runs a few million times while a page opens.
    final xs = <double>[], ys = <double>[], hs = <double>[];
    for (final (i, line) in sketch.strokes.indexed) {
      for (var n = 0; n < line.length; n += 3) {
        xs.add(line[n].dx);
        ys.add(line[n].dy);
        hs.add(sketch.heights[i][n]);
      }
    }
    final knownX = Float64List.fromList(xs), knownY = Float64List.fromList(ys);
    final knownH = Float64List.fromList(hs);
    final floor = hs.fold(double.infinity, math.min);
    final top = hs.fold(double.negativeInfinity, math.max);
    final span = math.max(260.0, top - floor);
    final grain = _Grain(trek.scene.seed);
    final heights = this.heights = Float64List(cols * rows);
    final off = _off = Float64List(cols * rows);
    void raise(int col, int row) {
      final x = _origin.dx + col * cell, y = _origin.dy + row * cell;
      var sum = 0.0, weight = 0.0, nearest = double.infinity;
      var seaside = 0.0;
      for (var n = 0; n < knownH.length; n++) {
        final dx = x - knownX[n], dy = y - knownY[n];
        final d2 = dx * dx + dy * dy;
        final w = 1 / ((d2 + 30) * (d2 + 30));
        sum += knownH[n] * w;
        weight += w;
        if (d2 < nearest) {
          nearest = d2;
          seaside = dx;
        }
      }
      final near = weight == 0 ? floor : sum / weight;
      final away = math.sqrt(nearest);
      final u = clamp01((near - floor) / span);
      // The sides of a valley, or of a mountain.
      final slope = away / (away + 130);
      final flank = lerp(.62, -.86, smoothstep(.12, .78, u)) * span * slope;
      final rough =
          (grain.at(x / 150, y / 150) - .5) * span * 1.15 * slope +
          (grain.at(x / 46 + 9, y / 46) - .5) * span * .3 * slope;
      var h = near + flank + rough;
      if (sea != 0) {
        // Towards the sea there is nothing but the slope down to it.
        final towards = clamp01(seaside * sea / 60);
        final shore = near * (1 - away / 56) - away * .35;
        h = lerp(h, math.min(h, shore), towards * clamp01(1.4 - near / 260));
      }
      heights[row * cols + col] = h;
      off[row * cols + col] = away;
    }

    // Every other point of every other row, and then those between them. Far
    // from the trail the land is soft enough to take the middle of its
    // neighbours, which is most of it.
    bool isKnown(int col, int row) =>
        (col.isEven || col == cols - 1) && (row.isEven || row == rows - 1);
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (isKnown(col, row)) raise(col, row);
      }
    }
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (isKnown(col, row)) continue;
        final r = row & ~1, c = col & ~1;
        final int right = math.min(c + 2, cols - 1), below = math.min(r + 2, rows - 1);
        final a = r * cols + c, b = r * cols + right, down = (below - r) * cols;
        if (off[a] < 130) {
          raise(col, row);
          continue;
        }
        double middle(Float64List grid) => col == c
            ? (grid[a] + grid[a + down]) / 2
            : row == r
            ? (grid[a] + grid[b]) / 2
            : (grid[a] + grid[b] + grid[a + down] + grid[b + down]) / 4;
        heights[row * cols + col] = middle(heights);
        off[row * cols + col] = middle(off);
      }
    }
    low = heights.reduce(math.min);
    high = heights.reduce(math.max);
  }

  void _fillLakes() {
    for (final place in sketch.places) {
      if (place.stop.kind != WaypointKind.lake) continue;
      const radius = 27.0;
      // On whichever side lies more level with the path.
      final km = place.kms.first;
      final along = sketch.at(math.min(km + .4, sketch.plan.km)) - sketch.at(math.max(0, km - .4));
      final unit = along.distance < 1 ? const Offset(0, -1) : along / along.distance;
      final normal = Offset(-unit.dy, unit.dx);
      final height = place.stop.altitudeM.toDouble();
      double tilt(Offset at) =>
          (heightAt(at) - height).abs() + math.max(0, radius * 1.3 - awayAt(at)) * 1000;
      final sides = [
        for (final side in [-1.0, 1.0]) place.at + normal * side * (radius + 13),
      ]..sort((a, b) => tilt(a).compareTo(tilt(b)));
      final at = sides.first;
      final shape = Noise(place.stop.altitudeM);
      final rim = [
        for (var i = 0; i < 14; i++)
          at + Offset.fromDirection(i / 14 * math.pi * 2, radius * (.78 + .34 * shape.next())),
      ];
      lakes.add((at: at, radius: radius, height: height, shore: smooth(rim, closed: true)));
      for (var row = 0; row < rows; row++) {
        for (var col = 0; col < cols; col++) {
          final d = (point(col, row) - at).distance;
          if (d > radius * 2.2) continue;
          final i = row * cols + col;
          heights[i] = lerp(height - 1, heights[i], smoothstep(radius * 1.02, radius * 2.2, d));
        }
      }
    }
  }

  static bool _isCrossing(WaypointKind kind) =>
      kind == WaypointKind.water || kind == WaypointKind.bridge;

  /// Whether the land will have water at this [place] of a sketch.
  static bool isWet(SketchPlace place) =>
      place.stop.kind == WaypointKind.lake || _isCrossing(place.stop.kind);

  void _runStreams() {
    for (final place in sketch.places) {
      if (!_isCrossing(place.stop.kind)) continue;
      final down = _flow(place.at, up: false), up = _flow(place.at, up: true);
      final line = [...up.reversed, ...down.skip(1)];
      if (line.length > 4) streams.add(smooth(line));
    }
    for (final lake in lakes) {
      final out = _flow(lake.at, up: false, escape: lake.radius * 1.6);
      if (out.length > 6) streams.add(smooth(out));
    }
  }

  /// The way water takes from [from], or came by.
  List<Offset> _flow(Offset from, {required bool up, double escape = 14}) {
    final line = [from];
    var at = from;
    var heading = Offset.zero;
    for (var i = 0; i < (up ? 22 : 46); i++) {
      const d = 7.0;
      final slope = Offset(
        heightAt(at.translate(d, 0)) - heightAt(at.translate(-d, 0)),
        heightAt(at.translate(0, d)) - heightAt(at.translate(0, -d)),
      );
      if (slope.distance < .01) break;
      final pull = slope / slope.distance * (up ? 1 : -1);
      heading = heading == Offset.zero ? pull : heading * .55 + pull * .45;
      if (heading.distance < .1) break;
      at += heading / heading.distance * 9;
      if (!bounds.deflate(4).contains(at)) break;
      final h = heightAt(at);
      // Water does not run uphill.
      if (!up && line.length * 9 > escape && h > heightAt(line.last) + 3) break;
      if (!up && sea != 0 && h < 0) break;
      // In a hollow it would only go round and round.
      if (line.length > 4 && line.take(line.length - 3).any((was) => (was - at).distance < 11)) {
        break;
      }
      line.add(at);
    }
    return line;
  }

  /// The lines of equal height [every] metres, the trail's own way of telling
  /// how steep it is.
  List<Contour> contours(double every) {
    final lines = <Contour>[];
    final first = (low / every).ceil(), last = (high / every).floor();
    for (var i = first; i <= last; i++) {
      final level = i * every;
      // Nobody needs the depth of the sea.
      if (sea != 0 && level <= 0) continue;
      lines.addAll(_trace(level + .01));
    }
    if (sea != 0) lines.addAll(_trace(.01));
    return lines;
  }

  /// Marching squares, with the pieces tied together.
  List<Contour> _trace(double level) {
    // Every crossing lies on one edge of the grid, and that edge names it.
    final points = <int, Offset>{};
    final links = <int, List<int>>{};
    int across(int c, int r) => (r * cols + c) * 2;
    int down(int c, int r) => (r * cols + c) * 2 + 1;
    void link(int a, int b) {
      (links[a] ??= []).add(b);
      (links[b] ??= []).add(a);
    }

    for (var r = 0; r < rows - 1; r++) {
      for (var c = 0; c < cols - 1; c++) {
        final a = _h(c, r), b = _h(c + 1, r), d = _h(c, r + 1), e = _h(c + 1, r + 1);
        // The line misses nearly every square.
        final isBelow = a < level;
        if (b < level == isBelow && d < level == isBelow && e < level == isBelow) continue;
        final on = <int>[];
        void edge(int key, double h1, double h2, int c1, int r1, int c2, int r2) {
          if (h1 < level == h2 < level) return;
          points[key] ??= Offset.lerp(point(c1, r1), point(c2, r2), (level - h1) / (h2 - h1))!;
          on.add(key);
        }

        edge(across(c, r), a, b, c, r, c + 1, r);
        edge(down(c + 1, r), b, e, c + 1, r, c + 1, r + 1);
        edge(across(c, r + 1), d, e, c, r + 1, c + 1, r + 1);
        edge(down(c, r), a, d, c, r, c, r + 1);
        if (on.length == 2) link(on[0], on[1]);
        if (on.length == 4) {
          // A saddle: the middle decides which corners belong together.
          final isHigh = (a + b + d + e) / 4 >= level;
          if (isHigh == (a >= level)) {
            link(on[0], on[1]);
            link(on[2], on[3]);
          } else {
            link(on[0], on[3]);
            link(on[1], on[2]);
          }
        }
      }
    }

    final lines = <Contour>[];
    final used = <int>{};
    List<Offset> follow(int start) {
      final line = <Offset>[];
      int? at = start;
      while (at != null && used.add(at)) {
        line.add(points[at]!);
        at = links[at]!.where((next) => !used.contains(next)).firstOrNull;
      }
      return line;
    }

    void keep(List<Offset> line, {required bool closed}) {
      if (line.length > 5) lines.add((height: level, line: line, closed: closed));
    }

    for (final MapEntry(:key, :value) in links.entries) {
      if (value.length == 1 && !used.contains(key)) keep(follow(key), closed: false);
    }
    for (final key in links.keys) {
      if (!used.contains(key)) keep(follow(key), closed: true);
    }
    return lines;
  }
}

/// A soft line through the middles between [points].
Path smooth(List<Offset> points, {bool closed = false}) {
  final path = Path();
  if (points.length < 3) return path;
  Offset mid(int i) => (points[i % points.length] + points[(i + 1) % points.length]) / 2;
  if (closed) {
    final start = mid(0);
    path.moveTo(start.dx, start.dy);
    for (var i = 1; i <= points.length; i++) {
      final p = points[i % points.length], m = mid(i);
      path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
    }
    return path..close();
  }
  path.moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length - 1; i++) {
    final p = points[i], m = i == points.length - 2 ? points.last : mid(i);
    path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
  }
  return path;
}

/// Soft randomness over a plane.
class _Grain {
  _Grain(int seed) {
    final noise = Noise(seed);
    _table = [for (var i = 0; i < 1024; i++) noise.next()];
  }

  late final List<double> _table;

  double _corner(int x, int y) => _table[(x * 73 + y * 151 + x * y * 7) & 1023];

  double at(double x, double y) {
    final i = x.floor(), j = y.floor();
    final u = smoothstep(0, 1, x - i), v = smoothstep(0, 1, y - j);
    return lerp(
      lerp(_corner(i, j), _corner(i + 1, j), u),
      lerp(_corner(i, j + 1), _corner(i + 1, j + 1), u),
      v,
    );
  }
}
