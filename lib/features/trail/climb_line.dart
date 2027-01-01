import 'dart:math' as math;
import 'dart:ui';

import '../../domain/domain.dart';

/// The climb of one walk as a shape that can be drawn into any frame.
///
/// It is made of what was recorded. A walk written down by hand or by a batch
/// has no trace; then the route stands in for it, as far as they walked.
class ClimbLine {
  ClimbLine._(this.points, {required this.isSketch})
    : _low = points.map((p) => p.dy).reduce(math.min),
      high = points.map((p) => p.dy).reduce(math.max);

  factory ClimbLine.of(TrekLog log, Trek? trek) {
    if (log.trace.length > 1) {
      final from = log.trace.first.km;
      return ClimbLine._([
        for (final point in log.trace) Offset(point.km - from, point.altitudeM.toDouble()),
      ], isSketch: false);
    }
    // A recording without a line never got anywhere.
    final reach = trek == null || log.viaLive
        ? 0.0
        : log.finished
        ? trek.routeKm
        : math.min(log.distanceKm, trek.routeKm);
    if (trek == null || reach <= 0) {
      final top = log.maxAltitudeM.toDouble();
      return ClimbLine._([
        Offset(0, top - log.ascentM),
        Offset(math.max(.1, log.distanceKm), top),
      ], isSketch: !log.viaLive);
    }
    return ClimbLine._([
      for (final place in trek.waypoints)
        if (place.km < reach) Offset(place.km, place.altitudeM.toDouble()),
      Offset(reach, trek.altitudeAt(reach)),
    ], isSketch: true);
  }

  /// Kilometres from where the walk began, and metres above the sea.
  final List<Offset> points;

  /// Drawn from the route, not from a recording.
  final bool isSketch;

  final double _low;
  final double high;

  double get km => math.max(.01, points.last.dx);

  /// A walk on the flat should look flat.
  double get _span => math.max(300, high - _low);

  Offset spot(Offset point, Rect frame) => Offset(
    frame.left + point.dx / km * frame.width,
    frame.bottom - (point.dy - _low) / _span * frame.height,
  );

  Offset get _highest => points.reduce((a, b) => b.dy > a.dy ? b : a);

  /// The highest place they stood, in [frame].
  Offset top(Rect frame) => spot(_highest, frame);

  /// How much of [width] to leave free at either side so that the highest point
  /// does not end up at the very edge.
  Rect framed(double width, double top, double bottom) {
    final at = _highest.dx / km;
    return Rect.fromLTRB(at < .2 ? width * .22 : 0, top, at > .8 ? width * .76 : width, bottom);
  }

  /// The climb as a skyline from edge to edge of a page [width] wide. Where the
  /// walk does not reach the edge, the hill simply runs out.
  Path skyline(Rect frame, double width) {
    final first = spot(points.first, frame), last = spot(points.last, frame);
    final ridge = Path()..moveTo(-2, math.max(first.dy, frame.bottom));
    if (frame.left > 0) {
      ridge.cubicTo(frame.left * .5, frame.bottom, frame.left * .6, first.dy, first.dx, first.dy);
    }
    ridge.extendWithPath(path(frame), Offset.zero);
    if (frame.right < width) {
      final room = width - frame.right;
      ridge.cubicTo(
        last.dx + room * .22,
        last.dy + 3,
        last.dx + room * .55,
        frame.bottom - (frame.bottom - last.dy) * .42,
        width + 2,
        frame.bottom - (frame.bottom - last.dy) * .34,
      );
    }
    return ridge;
  }

  /// The line itself, rounded a little where the points are far apart.
  Path path(Rect frame) {
    final spots = [for (final point in points) spot(point, frame)];
    final path = Path()..moveTo(spots.first.dx, spots.first.dy);
    for (var i = 1; i < spots.length; i++) {
      final a = spots[i - 1], b = spots[i];
      final reach = (b.dx - a.dx) * .38;
      reach < 3
          ? path.lineTo(b.dx, b.dy)
          : path.cubicTo(a.dx + reach, a.dy, b.dx - reach, b.dy, b.dx, b.dy);
    }
    return path;
  }
}

/// Where a line that only ever runs to the right crosses [x].
Offset crossing(PathMetric line, double x) {
  var a = 0.0, b = line.length;
  for (var i = 0; i < 16; i++) {
    final mid = (a + b) / 2;
    line.getTangentForOffset(mid)!.position.dx < x ? a = mid : b = mid;
  }
  return line.getTangentForOffset((a + b) / 2)!.position;
}
