import 'dart:math' as math;

import '../../core/scenery/noise.dart' show clamp01;
import '../../domain/domain.dart';
import 'walk_line.dart';

/// One walk as a hill on the skyline.
class SkylineHill {
  const SkylineHill({
    required this.log,
    required this.trek,
    required this.line,
    required this.from,
    required this.left,
    required this.right,
    required this.to,
  });

  final TrekLog log;
  final Trek? trek;
  final WalkLine line;

  /// Where the walk starts and ends on the skyline.
  final double left, right;

  /// Where its foothills do.
  final double from, to;

  double get middle => (left + right) / 2;

  /// Height of this hill alone at [x].
  double heightAt(double x) {
    if (x < left) return _flank(line.points.first.altitudeM, (left - x) / (left - from));
    if (x > right) return _flank(line.points.last.altitudeM, (x - right) / (to - right));
    return line.altitudeAt((x - left) / (right - left));
  }

  /// The slope between a camp and the plains, concave like a real one.
  static double _flank(double metres, double away) => metres * math.pow(1 - clamp01(away), 1.8);
}

/// Something someone walked, and the trek it was. The trek can be gone.
typedef Walk = ({TrekLog log, Trek? trek});

/// What lies behind someone who has come this far along the skyline.
typedef SkylineMoment = ({int treks, double km, double ascentM, int index, bool onHill});

/// Everything someone has walked, side by side on one scale, oldest first. The
/// hills are the real height lines; the dips between them are the way home.
class Skyline {
  const Skyline._({
    required this.hills,
    required this.ahead,
    required this.width,
    required this.topM,
  });

  /// Simulated walks are left out: nobody climbed them. [planned] is the trek
  /// they have booked next, which gets a place at the end of the line.
  factory Skyline.of(
    Iterable<Walk> walks, {
    ({Trek trek, DateTime start})? planned,
    double stretch = 1,
  }) {
    final real = [
      for (final walk in walks)
        if (!walk.log.simulated) walk,
    ]..sort((a, b) => a.log.startedAt.compareTo(b.log.startedAt));
    final all = [...real, if (planned != null) _asPlanned(planned.trek, planned.start)];
    final topM = all.fold(1500, (top, walk) => math.max(top, walk.log.maxAltitudeM)).toDouble();

    final hills = <SkylineHill>[];
    var x = 0.0;
    for (final walk in all) {
      final line = WalkLine.of(walk.log, walk.trek);
      // The higher it starts and ends, the longer the way from and to the
      // plains, or the land would fall off a cliff.
      double flank(double metres) => (24 + 118 * metres / topM) * stretch;
      // By the root of the distance: a long trek is wider, without pushing
      // every day walk out of sight.
      final width = (86 + 30 * math.sqrt(walk.log.distanceKm)) * stretch;
      final before = flank(line.points.first.altitudeM), after = flank(line.points.last.altitudeM);
      hills.add(
        SkylineHill(
          log: walk.log,
          trek: walk.trek,
          line: line,
          from: x,
          left: x + before,
          right: x + before + width,
          to: x + before + width + after,
        ),
      );
      // Foothills run into each other.
      x += before + width + after - 44 * stretch;
    }
    final ahead = planned == null ? null : hills.removeLast();
    return Skyline._(
      hills: hills,
      ahead: ahead,
      width: hills.isEmpty ? 0 : hills.last.to,
      topM: topM,
    );
  }

  static Walk _asPlanned(Trek trek, DateTime start) => (
    log: TrekLog(
      id: 'planned',
      userId: '',
      trekId: trek.id,
      startedAt: start,
      duration: Duration.zero,
      distanceKm: trek.distanceKm,
      ascentM: trek.ascentM,
      maxAltitudeM: trek.high.altitudeM,
    ),
    trek: trek,
  );

  final List<SkylineHill> hills;

  /// The trek that is booked next. Not walked, so it counts for nothing yet.
  final SkylineHill? ahead;
  final double width;

  /// The highest any of them went, and never less than 1,500 m, or a stroll by
  /// the sea would look like the Himalaya.
  final double topM;

  /// Height of the land at [x].
  double heightAt(double x) {
    var height = 0.0;
    for (final hill in hills) {
      if (x >= hill.from && x <= hill.to) height = math.max(height, hill.heightAt(x));
    }
    if (height > 0 || hills.isEmpty) return height;
    return x < hills.first.from
        ? hills.first.heightAt(hills.first.from)
        : hills.last.heightAt(hills.last.to);
  }

  /// Everything walked by someone standing at [x].
  SkylineMoment at(double x) {
    var treks = 0, index = 0;
    var km = 0.0, ascent = 0.0;
    var onHill = false;
    for (final (i, hill) in hills.indexed) {
      if (x >= hill.from) index = i;
      final share = clamp01((x - hill.left) / (hill.right - hill.left));
      if (share > 0 && share < 1) onHill = true;
      // Standing at the last camp is having walked it, whatever rounding says.
      final isDone = share > .999;
      if (isDone && hill.log.finished) treks++;
      km += hill.log.distanceKm * (isDone ? 1 : share);
      ascent += hill.log.ascentM * (isDone ? 1 : hill.line.climbedShare(share));
    }
    return (treks: treks, km: km, ascentM: ascent, index: index, onHill: onHill);
  }
}
