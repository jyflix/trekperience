import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/scene_spec.dart';
import '../../core/theme/space.dart';
import '../../domain/domain.dart';

/// Outline of a stamp. It says what sort of place the trek goes to.
enum StampShape { arch, round, hexagon, octagon, scallop, oval, fort, ticket }

/// How the stamp of a trek looks: the outline from the kind of place, the ink
/// from the part of India. Worked out from the trek, so one that an organiser
/// adds gets a stamp of its own as well.
@immutable
class StampStyle {
  const StampStyle({
    required this.shape,
    required this.ink,
    required this.tilt,
    required this.seed,
  });

  factory StampStyle.of(Trek trek) {
    final seed = trek.id.codeUnits.fold(7, (sum, unit) => (sum * 31 + unit) & 0xFFFFFF);
    return StampStyle(
      shape: shapeOf(trek),
      ink: inkOf(trek.region),
      // Nobody stamps a passport quite straight.
      tilt: (seed.isEven ? 1 : -1) * (.05 + (seed % 97) / 97 * .12),
      seed: seed,
    );
  }

  final StampShape shape;
  final Color ink;

  /// In radians.
  final double tilt;
  final int seed;

  /// The box every stamp is drawn in. Scale the canvas, not the numbers.
  static const box = Size(200, 200);

  static StampShape shapeOf(Trek trek) {
    final marks = trek.scene.landmarks;
    if (marks.contains(Landmark.fort)) return StampShape.fort;
    if (trek.scene.land == Landform.coast || trek.region == TrekRegion.islands) {
      return StampShape.oval;
    }
    if (marks.contains(Landmark.rootBridge)) return StampShape.ticket;
    if (trek.scene.flora == Flora.blossom) return StampShape.scallop;
    if (marks.contains(Landmark.lake)) return StampShape.round;
    final kinds = {for (final point in trek.waypoints) point.kind};
    final top = trek.waypoints.fold<Waypoint?>(
      null,
      (best, point) => best == null || point.altitudeM > best.altitudeM ? point : best,
    );
    if (top?.kind == WaypointKind.summit) return StampShape.arch;
    if (kinds.contains(WaypointKind.pass)) return StampShape.hexagon;
    return StampShape.octagon;
  }

  /// Ink pads come in few colours, so each region keeps one.
  static Color inkOf(TrekRegion region) => switch (region) {
    TrekRegion.garhwal => const Color(0xFF2B3F8C),
    TrekRegion.kumaon => const Color(0xFF4A3F95),
    TrekRegion.himachal => const Color(0xFF6A357F),
    TrekRegion.kashmir => const Color(0xFFB82549),
    TrekRegion.ladakh => const Color(0xFF96500F),
    TrekRegion.sikkimDarjeeling => const Color(0xFF1C6147),
    TrekRegion.northeast => const Color(0xFF0E6670),
    TrekRegion.sahyadri => const Color(0xFF99352B),
    TrekRegion.westernGhats => const Color(0xFF3B6E25),
    TrekRegion.aravalli => const Color(0xFF84324F),
    TrekRegion.islands => const Color(0xFF176093),
  };

  Path get outline => _outlines[shape]!.$1;

  /// The thin second line inside the first.
  Path get inner => _outlines[shape]!.$2;

  /// Where the hill ends.
  Path get window => _outlines[shape]!.$3;

  static final _outlines = {
    for (final shape in StampShape.values)
      shape: switch (shape) {
        // Battlements do not shrink, they move in.
        StampShape.fort => (_fort(0), _fort(7), _fort(11)),
        _ => (_draw(shape), _shrunk(_draw(shape), .915), _shrunk(_draw(shape), .875)),
      },
  };

  /// How much room the outline leaves for words, and where. All but the widths
  /// are shares of its height.
  ({double name, double state, double date, List<double> rows}) get room => switch (shape) {
    StampShape.arch => (name: 122, state: 112, date: 104, rows: _tallRows),
    StampShape.fort => (name: 140, state: 130, date: 120, rows: const [.26, .39, .715, .815, .90]),
    StampShape.ticket => (name: 144, state: 130, date: 110, rows: const [.21, .38, .70, .80, .88]),
    StampShape.octagon => (name: 146, state: 112, date: 82, rows: const [.23, .375, .70, .80, .88]),
    StampShape.hexagon => (
      name: 142,
      state: 96,
      date: 70,
      rows: const [.25, .385, .655, .747, .82],
    ),
    StampShape.round => (name: 140, state: 108, date: 82, rows: const [.225, .37, .68, .782, .865]),
    StampShape.scallop => (
      name: 134,
      state: 100,
      date: 74,
      rows: const [.235, .375, .67, .77, .848],
    ),
    StampShape.oval => (name: 142, state: 112, date: 84, rows: const [.21, .375, .69, .79, .875]),
  };

  static const _tallRows = [.235, .375, .715, .815, .898];

  static Path _draw(StampShape shape) => switch (shape) {
    StampShape.arch => const StoneBorder(
      foot: 14,
    ).getOuterPath(const Rect.fromLTWH(24, 6, 152, 188)),
    StampShape.round => Path()..addOval(const Rect.fromLTWH(7, 7, 186, 186)),
    StampShape.oval => Path()..addOval(const Rect.fromLTWH(2, 20, 196, 160)),
    StampShape.hexagon => _polygon(6, 98, 94, -math.pi / 2),
    StampShape.octagon => _polygon(8, 99, 99, -math.pi / 2 + math.pi / 8),
    StampShape.scallop => _scallop(),
    StampShape.fort => _fort(0),
    StampShape.ticket => _ticket(),
  };

  static Path _polygon(int sides, double rx, double ry, double from) => Path()
    ..addPolygon([
      for (var i = 0; i < sides; i++)
        Offset(
          100 + rx * math.cos(from + i * 2 * math.pi / sides),
          100 + ry * math.sin(from + i * 2 * math.pi / sides),
        ),
    ], true);

  /// A flower seen from above.
  static Path _scallop() {
    const petals = 14;
    final path = Path();
    for (var i = 0; i <= petals; i++) {
      final a = i * 2 * math.pi / petals - math.pi / 2;
      final at = Offset(100 + 88 * math.cos(a), 100 + 88 * math.sin(a));
      i == 0 ? path.moveTo(at.dx, at.dy) : path.arcToPoint(at, radius: const Radius.circular(20.5));
    }
    return path..close();
  }

  /// A wall with battlements, moved in by [by].
  static Path _fort(double by) {
    const left = 16.0, right = 184.0, top = 12.0, wall = 30.0, foot = 190.0;
    const merlons = 5;
    const step = (right - left) / (merlons * 2 - 1);
    final path = Path()
      ..moveTo(left + by, foot - by)
      ..lineTo(left + by, top + by);
    for (var i = 0; i < merlons - 1; i++) {
      final gap = left + (i * 2 + 1) * step;
      path
        ..lineTo(gap - by, top + by)
        ..lineTo(gap - by, wall + by)
        ..lineTo(gap + step + by, wall + by)
        ..lineTo(gap + step + by, top + by);
    }
    return path
      ..lineTo(right - by, top + by)
      ..lineTo(right - by, foot - by)
      ..close();
  }

  static Path _shrunk(Path path, double by) {
    final c = path.getBounds().center;
    return path.transform(
      (Matrix4.translationValues(c.dx, c.dy, 0)
            ..scaleByDouble(by, by, 1, 1)
            ..translateByDouble(-c.dx, -c.dy, 0, 1))
          .storage,
    );
  }

  static Path _ticket() {
    const r = Rect.fromLTWH(8, 18, 184, 164);
    const bite = Radius.circular(17);
    return Path()
      ..moveTo(r.left + 17, r.top)
      ..lineTo(r.right - 17, r.top)
      ..arcToPoint(Offset(r.right, r.top + 17), radius: bite, clockwise: false)
      ..lineTo(r.right, r.bottom - 17)
      ..arcToPoint(Offset(r.right - 17, r.bottom), radius: bite, clockwise: false)
      ..lineTo(r.left + 17, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - 17), radius: bite, clockwise: false)
      ..lineTo(r.left, r.top + 17)
      ..arcToPoint(Offset(r.left + 17, r.top), radius: bite, clockwise: false)
      ..close();
  }
}
