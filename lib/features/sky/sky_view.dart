import 'dart:math' as math;
import 'dart:ui';

import '../../domain/sky/turn.dart';

/// Which part of the sky is on the screen.
///
/// The sky is laid flat in such a way that small shapes keep their shape
/// (a stereographic projection), so a figure looks the same in the corner as in
/// the middle.
class SkyView {
  const SkyView({
    required this.right,
    required this.up,
    required this.ahead,
    required this.scale,
    required this.centre,
    required this.size,
  });

  /// Looking towards a bearing and a height, head upright.
  factory SkyView.towards({
    required double azimuth,
    required double altitude,
    required double scale,
    required Offset centre,
    required Size size,
  }) {
    final ahead = wayTowards(azimuth, altitude);
    final right = (x: math.cos(azimuth), y: -math.sin(azimuth), z: 0.0);
    return SkyView(
      right: right,
      up: right.cross(ahead),
      ahead: ahead,
      scale: scale,
      centre: centre,
      size: size,
    );
  }

  /// Looking where a phone is pointed, tilted as it is held.
  factory SkyView.held(
    Turn held, {
    required double scale,
    required Offset centre,
    required Size size,
  }) => SkyView(
    right: held((x: 1, y: 0, z: 0)),
    up: held((x: 0, y: 1, z: 0)),
    ahead: held((x: 0, y: 0, z: -1)),
    scale: scale,
    centre: centre,
    size: size,
  );

  final Way right;
  final Way up;
  final Way ahead;

  /// Points on the screen for one radian, in the middle.
  final double scale;

  /// Where on the screen [ahead] is.
  final Offset centre;
  final Size size;

  /// Cosine of the angle from the middle beyond which nothing is drawn.
  static const behind = -.6;

  Offset? project(Way way) {
    final f = ahead.dot(way);
    if (f < behind) return null;
    final k = 2 * scale / (1 + f);
    return Offset(centre.dx + right.dot(way) * k, centre.dy - up.dot(way) * k);
  }

  /// Like [project], for the corners of a mesh: what lies behind is put far
  /// out on its own side instead of left out.
  Offset throwTo(Way way) {
    final f = math.max(-.92, ahead.dot(way));
    final k = 2 * scale / (1 + f);
    return Offset(centre.dx + right.dot(way) * k, centre.dy - up.dot(way) * k);
  }

  /// Writes the turned and flattened [ways] (three numbers each) into [out]
  /// (two each), leaving out what is not on the screen. Says how many it wrote.
  ///
  /// [stars] is the turn from the star list to the camp. Everything is plain
  /// numbers here, because this runs for 1,600 stars sixty times a second.
  int scatter(List<double> ways, Turn stars, List<double> out, {double margin = 6}) {
    final r = stars.back(right), u = stars.back(up), a = stars.back(ahead);
    final rx = r.x, ry = r.y, rz = r.z;
    final ux = u.x, uy = u.y, uz = u.z;
    final ax = a.x, ay = a.y, az = a.z;
    final cx = centre.dx, cy = centre.dy;
    final w = size.width + margin, h = size.height + margin;
    final k2 = 2 * scale;
    var n = 0;
    for (var i = 0; i < ways.length; i += 3) {
      final x = ways[i], y = ways[i + 1], z = ways[i + 2];
      final f = ax * x + ay * y + az * z;
      if (f < 0) continue;
      final k = k2 / (1 + f);
      final px = cx + (rx * x + ry * y + rz * z) * k;
      if (px < -margin || px > w) continue;
      final py = cy - (ux * x + uy * y + uz * z) * k;
      if (py < -margin || py > h) continue;
      out[n++] = px;
      out[n++] = py;
    }
    return n;
  }

  bool shows(Offset? p, [double margin = 0]) =>
      p != null &&
      p.dx > -margin &&
      p.dy > -margin &&
      p.dx < size.width + margin &&
      p.dy < size.height + margin;
}
