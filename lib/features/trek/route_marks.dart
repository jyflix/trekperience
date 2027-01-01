import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../domain/models/trek.dart';
import 'route_sketch.dart';

/// What can be taken off the map.
enum RouteLayer {
  camps('Camps', Icons.bedtime_outlined),
  water('Water', Icons.water_drop_outlined),
  heights('Heights', Icons.terrain_rounded);

  const RouteLayer(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// A stone on the map, with all that does not change while it is on screen.
class MapStone {
  const MapStone({
    required this.place,
    required this.name,
    required this.height,
    required this.icon,
    required this.isNight,
    required this.isKey,
    required this.onRight,
  });

  final SketchPlace place;
  final String name;

  /// How high it is, in words.
  final String height;
  final IconData icon;

  /// Whether someone sleeps here.
  final bool isNight;

  /// The trailhead and the top, which are always there.
  final bool isKey;

  /// Which side its name has room on.
  final bool onRight;

  /// From the trail to the foot of the stone.
  Offset get aside => Offset(onRight ? 17 : -17, 3);

  /// The layer it goes away with, if any.
  RouteLayer? get layer => isKey
      ? null
      : isNight || place.stop.kind == WaypointKind.camp
      ? RouteLayer.camps
      : switch (place.stop.kind) {
          WaypointKind.water || WaypointKind.lake || WaypointKind.bridge => RouteLayer.water,
          _ => null,
        };
}

/// The parts of the trail that are worked out once.
class TrailInk {
  TrailInk(this.sketch, {required double markEvery}) {
    for (final stroke in sketch.strokes) {
      var d = 0.0, from = stroke.first;
      var inked = true;
      for (var n = 1; n < stroke.length; n++) {
        d += (stroke[n] - stroke[n - 1]).distance;
        if (d < (inked ? 7 : 5.5)) continue;
        if (inked) _dashes.add((from, stroke[n]));
        from = stroke[n];
        inked = !inked;
        d = 0;
      }
    }

    for (var km = markEvery; km < sketch.plan.km - .01; km += markEvery) {
      final at = sketch.at(km);
      // Only the first time by, and not on top of a stone.
      if (_isKnown(at, km)) continue;
      if (marks.any((mark) => (mark.at - at).distance < 40)) continue;
      if (sketch.places.any((place) => (place.at - at).distance < 34)) continue;
      marks.add((
        at: at,
        text: km == km.roundToDouble() ? '${km.round()} km' : '${km.toStringAsFixed(1)} km',
      ));
    }
  }

  /// Whether the walk has been at this point before.
  bool _isKnown(Offset at, double km) {
    for (var i = 0; i < sketch.points.length && sketch.kms[i] < km * .97; i++) {
      if ((sketch.points[i] - at).distance < 5) return true;
    }
    return false;
  }

  final RouteSketch sketch;
  final _dashes = <(Offset, Offset)>[];
  Path _line = Path();
  int _drawn = 0;
  final marks = <({Offset at, String text})>[];

  /// The line with [share] of it drawn. In one piece, for a phone draws loose
  /// dashes one at a time.
  Path line(double share) {
    final count = (_dashes.length * share).floor();
    if (count != _drawn) {
      _drawn = count;
      _line = Path();
      for (final (from, to) in _dashes.take(count)) {
        _line
          ..moveTo(from.dx, from.dy)
          ..lineTo(to.dx, to.dy);
      }
    }
    return _line;
  }

  /// A step that puts about eight marks on a walk of [km].
  static double stepFor(double km) {
    for (final step in const [.5, 1.0, 2.0, 5.0, 10.0]) {
      if (km / step <= 12) return step;
    }
    return 20;
  }
}

/// A stone for every place on [sketch], with its name on whichever side the
/// trail leaves free.
List<MapStone> stonesOf(RouteSketch sketch, Trek trek, {required bool feet}) {
  final plan = sketch.plan;
  final top = plan.top;
  final beds = <int>{};
  for (final day in plan.days) {
    if (day.isLast || day.bed == null) continue;
    var best = -1;
    for (final (i, stop) in plan.stops.indexed) {
      if (stop.name != day.bed) continue;
      if (best < 0 || (stop.km - day.toKm).abs() < (plan.stops[best].km - day.toKm).abs()) {
        best = i;
      }
    }
    if (best >= 0) beds.add(sketch.placeOf[best]);
  }
  return [
    for (final (i, place) in sketch.places.indexed)
      MapStone(
        place: place,
        name: place.stop.name,
        height: Format.altitude(place.stop.altitudeM, feet: feet),
        icon: _iconOf(place.stop.kind, trek),
        isNight: beds.contains(i),
        isKey: i == 0 || place.stop == top,
        onRight: _roomOnRight(sketch, place.at),
      ),
  ];
}

/// Whether the trail leaves more room to the right of [at] than to the left.
bool _roomOnRight(RouteSketch sketch, Offset at) {
  var right = 0, left = 0;
  for (final stroke in sketch.strokes) {
    for (final p in stroke) {
      if ((p.dy - at.dy + 12).abs() > 26 || (p.dx - at.dx).abs() > 130) continue;
      if (p.dx > at.dx + 8) right++;
      if (p.dx < at.dx - 8) left++;
    }
  }
  return right <= left;
}

IconData _iconOf(WaypointKind kind, Trek trek) => switch (kind) {
  WaypointKind.village => Icons.cottage_outlined,
  WaypointKind.camp => Icons.bedtime_outlined,
  WaypointKind.lake => Icons.waves_rounded,
  WaypointKind.meadow => Icons.grass_rounded,
  WaypointKind.pass => Icons.landscape_outlined,
  WaypointKind.summit => Icons.flag_outlined,
  WaypointKind.water => Icons.water_drop_outlined,
  WaypointKind.fort => Icons.fort_outlined,
  // Painted by hand on its stone.
  WaypointKind.bridge => Icons.commit_rounded,
  WaypointKind.viewpoint => Icons.visibility_outlined,
  WaypointKind.beach => Icons.beach_access_outlined,
  WaypointKind.monastery =>
    trek.region.isHimalayan ? Icons.temple_buddhist_outlined : Icons.temple_hindu_outlined,
};
