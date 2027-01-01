import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Where everyone stands: evenly along an oval, the first at the top.
class RingShape {
  RingShape({
    required this.width,
    required double height,
    required this.count,
    required Size spot,
  }) {
    // The fewer there are, the larger the stones: they are hit with gloves on.
    for (final size in const [1.45, 1.3, 1.15, 1.0]) {
      final room = spot * size;
      final a = (width - room.width - 6) / 2;
      var b = math.min((height - room.height - 12) / 2, a * 1.5);
      // The middle has something to say as well.
      b = math.max(b, math.max(a, (_leastInside + room.height) / 2));
      // At the sides they stand below each other, and no cap may hide a name.
      final needed = count * (room.height + 2);
      final isTight = _around(a, b) < needed || a * 2 - room.width < _leastInside;
      if (isTight && size > 1) continue;
      while (_around(a, b) < needed) {
        b += 8;
      }
      this.size = size;
      this.spot = room;
      radius = Offset(a, b);
      this.height = b * 2 + room.height + 12;
      break;
    }
    _spread();
  }

  static const _leastInside = 118.0;

  final double width;
  final int count;

  /// How much larger than usual everybody is.
  late final double size;

  /// The room one person takes up, name included.
  late final Size spot;
  late final double height;
  late final Offset radius;
  final _angles = <double>[];

  Offset get centre => Offset(width / 2, height / 2);

  Size get inner => Size(radius.dx * 2 - spot.width - 14, radius.dy * 2 - spot.height - 14);

  Offset _on(double angle) =>
      centre + Offset(math.sin(angle) * radius.dx, -math.cos(angle) * radius.dy);

  Offset at(int i) => _on(_angles[i]);

  double angle(int i) => _angles[i % count] + (i >= count ? 2 * math.pi : 0);

  Offset point(double angle) => _on(angle);

  Offset out(int i) {
    final way = at(i) - centre;
    return way / way.distance;
  }

  /// A place in the middle for number [order] of [of] people, and how much
  /// larger they are there.
  (Offset, double) gathered(int order, int of) {
    double grownWith(int across) => math.min(
      2.1,
      math.min(
        inner.width / across / (spot.width * .92),
        inner.height / (of / across).ceil() / spot.height,
      ),
    );
    // Beside or below each other, whichever lets them be larger.
    var across = 1;
    for (var more = 2; more <= of; more++) {
      if (grownWith(more) > grownWith(across)) across = more;
    }
    final grow = grownWith(across), rows = (of / across).ceil();
    final row = order ~/ across, inRow = math.min(across, of - row * across);
    return (
      centre +
          Offset(
            (order % across - (inRow - 1) / 2) * spot.width * .92 * grow,
            (row - (rows - 1) / 2) * spot.height * grow,
          ),
      grow,
    );
  }

  static double _around(double a, double b) => 2 * math.pi * math.sqrt((a * a + b * b) / 2);

  /// Even steps along the line, not even angles: an oval is longer at its sides.
  void _spread() {
    const fine = 720;
    final lengths = [0.0];
    for (var i = 1; i <= fine; i++) {
      lengths.add(
        lengths.last + (_on(2 * math.pi * i / fine) - _on(2 * math.pi * (i - 1) / fine)).distance,
      );
    }
    var at = 0;
    for (var i = 0; i < count; i++) {
      while (lengths[at] < lengths.last * i / count) {
        at++;
      }
      _angles.add(2 * math.pi * at / fine);
    }
  }
}
