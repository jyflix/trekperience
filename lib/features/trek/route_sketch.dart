import 'dart:math' as math;
import 'dart:ui';

import '../../core/scenery/noise.dart';
import '../../domain/models/trek.dart';
import 'walk_plan.dart';

/// A place on the sketch. One that is passed twice has one stone.
class SketchPlace {
  SketchPlace(this.stop);

  final Waypoint stop;

  /// Where it stands on the paper.
  Offset at = Offset.zero;

  /// The kilometres at which the walk comes by.
  final List<double> kms = [];
}

/// A route laid out on paper.
///
/// A trek knows how far apart its places are and how high, in walking order,
/// but not which way the path turns. So the order, the loops and the climbs
/// are real and the bends are drawn: gentle where the trail is level, zigzags
/// where it is steep. The trailhead is at the foot of the page, and the
/// further from it, the higher up a place stands.
class RouteSketch {
  RouteSketch(this.plan, {int seed = 1}) : _noise = Noise(seed) {
    _meet();
    _place();
    _draw();
    final box = _around(points);
    final top = box.top - 210, bottom = box.bottom + 190;
    // A long walk needs land beside it too, or from afar it is only a strip.
    final half = math.max(300, (bottom - top) * .27);
    bounds = Rect.fromLTRB(
      math.min(box.left - 190, box.center.dx - half),
      top,
      math.max(box.right + 190, box.center.dx + half),
      bottom,
    );
  }

  final WalkPlan plan;
  final Noise _noise;

  /// Every place once, in the order they are first met.
  final places = <SketchPlace>[];

  /// For each of the plan's stops, which place it is.
  final placeOf = <int>[];

  /// The walk from the first step to the last, and the kilometre at each of
  /// its points. A path walked twice is in here twice.
  final points = <Offset>[];
  final kms = <double>[];

  /// The same without the repeats, for drawing.
  final strokes = <List<Offset>>[];

  /// Ground heights that go with [strokes].
  final heights = <List<double>>[];

  /// The sheet of paper.
  late final Rect bounds;

  static const _stepPx = 5.0;

  /// The point on the path after [km].
  Offset at(double km) {
    if (points.isEmpty) return Offset.zero;
    if (km <= kms.first) return points.first;
    if (km >= kms.last) return points.last;
    final i = _indexAfter(km);
    final span = kms[i] - kms[i - 1];
    return Offset.lerp(points[i - 1], points[i], span <= 0 ? 1 : (km - kms[i - 1]) / span)!;
  }

  /// The path between two distances, as one line.
  Path pathBetween(double fromKm, double toKm) {
    final path = Path();
    final start = at(fromKm), end = at(toKm);
    path.moveTo(start.dx, start.dy);
    for (var i = _indexAfter(fromKm); i < points.length && kms[i] < toKm; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    return path..lineTo(end.dx, end.dy);
  }

  int _indexAfter(double km) {
    var low = 0, high = kms.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      kms[mid] > km ? high = mid : low = mid + 1;
    }
    return low;
  }

  /// Gives every stop its place, and the same one to a place met again.
  void _meet() {
    for (final stop in plan.stops) {
      var i = places.lastIndexWhere((place) => place.stop.isSamePlace(stop));
      // Two stops in a row are never one place.
      if (placeOf.isNotEmpty && i == placeOf.last) i = -1;
      if (i < 0) {
        i = places.length;
        places.add(SketchPlace(stop));
      }
      places[i].kms.add(stop.km);
      placeOf.add(i);
    }
  }

  /// How far each place is from the trailhead by the shortest way.
  List<double> _distances() {
    final far = List.filled(places.length, double.infinity)..[0] = 0;
    for (var round = 0; round < places.length; round++) {
      for (var i = 1; i < placeOf.length; i++) {
        final a = placeOf[i - 1], b = placeOf[i];
        final km = plan.stops[i].km - plan.stops[i - 1].km;
        far[b] = math.min(far[b], far[a] + km);
        far[a] = math.min(far[a], far[b] + km);
      }
    }
    return far;
  }

  void _place() {
    if (places.isEmpty) return;
    final far = _distances();

    // Each time the walk turns to somewhere new after coming back to a place
    // it knows, or starts to come home by another way, it gets its own side.
    final lane = List.filled(places.length, 0);
    var now = 0;
    for (var i = 1; i < placeOf.length; i++) {
      final here = placeOf[i], before = placeOf[i - 1];
      final isNew = places[here].kms.first == plan.stops[i].km;
      if (!isNew) continue;
      final cameBack = places[before].kms.first != plan.stops[i - 1].km;
      final turnsHome =
          far[here] < far[before] && i > 1 && far[before] >= far[placeOf[i - 2]] && !cameBack;
      if (cameBack || turnsHome) now++;
      lane[here] = now;
    }
    final lanes = now + 1;

    final order = [for (var i = 0; i < places.length; i++) i]
      ..sort((a, b) => far[a].compareTo(far[b]));
    final longest = far.reduce(math.max);
    final perKm = (places.length * 96.0).clamp(560.0, 1500.0) / math.max(.1, longest);
    final lastIn = <int, double>{};
    var height = 0.0, before = 0.0;
    for (final i in order) {
      height += math.min(260, (far[i] - before) * perKm);
      before = far[i];
      if (lastIn[lane[i]] case final last?) height = math.max(height, last + 92);
      lastIn[lane[i]] = height;

      final sway = math.sin(i * 1.9 + _noise.at(7.3) * 6) * (lanes == 1 ? 74 : 34);
      final side = switch (lane[i]) {
        0 => lanes == 1 ? 0.0 : -1.0,
        1 => 1.0,
        final n => n.isEven ? -.1 : 1.9,
      };
      // The furthest place stands between the way there and the way back.
      final share = i == 0
          ? 0.0
          : far[i] == longest && lanes > 1
          ? .35
          : 1.0;
      places[i].at = Offset(side * 104 * share + (i == 0 ? 0 : sway), -height);
    }
  }

  void _draw() {
    if (places.length < 2) return;
    final known = <(int, int), List<({List<Offset> line, double km})>>{};
    for (var i = 1; i < placeOf.length; i++) {
      final a = placeOf[i - 1], b = placeOf[i];
      final from = plan.stops[i - 1].km, to = plan.stops[i].km;
      final key = a < b ? (a, b) : (b, a);
      final before = known[key] ?? const [];
      final same = before.where((way) => (way.km - (to - from)).abs() / way.km < .2).firstOrNull;
      List<Offset> line;
      if (same != null) {
        line = (same.line.first - places[a].at).distance < 1
            ? same.line
            : same.line.reversed.toList();
      } else {
        line = _bend(i, a, b, bow: _bow(a, b, isSecond: before.isNotEmpty));
        known.putIfAbsent(key, () => []).add((line: line, km: to - from));
        strokes.add(line);
        heights.add([
          for (var n = 0; n < line.length; n++)
            plan.altitudeAt(from + (to - from) * n / (line.length - 1)),
        ]);
      }
      for (var n = points.isEmpty ? 0 : 1; n < line.length; n++) {
        points.add(line[n]);
        kms.add(from + (to - from) * n / (line.length - 1));
      }
    }
  }

  /// How far to the side a straight way swings out when other places lie
  /// between its two ends, so that it does not run over them.
  double _bow(int a, int b, {required bool isSecond}) {
    final from = places[a].at, to = places[b].at;
    final along = to - from;
    final length = along.distance;
    if (length < 1) return 0;
    final normal = Offset(-along.dy, along.dx) / length;
    var sum = 0.0, count = 0;
    for (final place in places) {
      if (place == places[a] || place == places[b]) continue;
      final off = place.at - from;
      final share = (off.dx * along.dx + off.dy * along.dy) / (length * length);
      if (share < .05 || share > .95) continue;
      final aside = off.dx * normal.dx + off.dy * normal.dy;
      if (aside.abs() > 130) continue;
      sum += aside;
      count++;
    }
    if (count == 0) return isSecond ? 70 : 0;
    return (sum >= 0 ? -1 : 1) * (70 + math.min(90, length * .16));
  }

  /// The line from one place to the next.
  List<Offset> _bend(int i, int a, int b, {required double bow}) {
    final from = places[a].at, to = places[b].at;
    final length = (to - from).distance;
    // Head off in the direction the walk came from and is going to, unless it
    // turns round there.
    Offset heading(int? before, int here, int? after) {
      final back = before == null ? null : places[here].at - places[before].at;
      final on = after == null ? null : places[after].at - places[here].at;
      Offset unit(Offset? o) => o == null || o.distance < 1 ? Offset.zero : o / o.distance;
      final sum = unit(back) + unit(on);
      return sum.distance < .7 ? unit(here == a ? on : back) : sum / sum.distance;
    }

    final u = heading(i > 1 ? placeOf[i - 2] : null, a, b);
    final v = heading(a, b, i + 1 < placeOf.length ? placeOf[i + 1] : null);
    final stretch = math.min(length, 220.0);

    final km = plan.stops[i].km - plan.stops[i - 1].km;
    final climb = (plan.stops[i].altitudeM - plan.stops[i - 1].altitudeM).abs();
    final steep = smoothstep(130, 330, climb / math.max(.1, km));
    final bends = math.max(1, (length / 34).round());
    final seed = i * 3.7;

    final n = math.max(8, (length / _stepPx).round());
    final line = <Offset>[];
    for (var s = 0; s <= n; s++) {
      final t = s / n, t2 = t * t, t3 = t2 * t;
      final p =
          from * (2 * t3 - 3 * t2 + 1) +
          u * ((t3 - 2 * t2 + t) * stretch) +
          to * (3 * t2 - 2 * t3) +
          v * ((t3 - t2) * stretch);
      final along = length < 1 ? const Offset(0, -1) : (to - from) / length;
      final normal = Offset(-along.dy, along.dx);
      final ends = math.min(1.0, math.sin(t * math.pi) * 2.2);
      final wander = (_noise.layered(t * length / 90 + seed, octaves: 2) - .5) * 46 * (1 - steep);
      // Rounded corners, like a path dug into a slope.
      final zig = math.sin(t * bends * math.pi);
      final zag = zig.sign * math.pow(zig.abs(), .7) * 15 * steep;
      line.add(p + normal * ((wander + zag) * ends + bow * math.sin(t * math.pi)));
    }
    // It has to start and end at the stones, whatever the sums say.
    line
      ..first = from
      ..last = to;
    return line;
  }

  static Rect _around(List<Offset> points) {
    if (points.isEmpty) return Rect.zero;
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final p in points) {
      left = math.min(left, p.dx);
      right = math.max(right, p.dx);
      top = math.min(top, p.dy);
      bottom = math.max(bottom, p.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
}
