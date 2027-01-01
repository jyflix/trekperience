import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'trail_day.dart';

/// One day's walk as a ridge that fills a box: every place on the way has a spot
/// on its line, and under the line is ground.
class DayRidge {
  DayRidge(this.day, this.size, {this.side = 48, this.floor = 72, this.head = 34});

  final TrailDay day;
  final Size size;

  /// Room left and right of the walk, under its lowest place, over its highest.
  final double side, floor, head;

  /// A day by the sea is not drawn like a pass.
  static const _leastRangeM = 260;

  late final double _low = _heights.reduce(math.min);
  late final double _range = math.max(_heights.reduce(math.max) - _low, _leastRangeM.toDouble());
  late final List<double> _heights = [for (final point in day.points) point.altitudeM.toDouble()];

  double get _width => size.width - 2 * side;

  double xAt(double km) => day.walks ? side + km / day.km * _width : size.width / 2;

  double yAt(double x) {
    final along = ((x - side) / _width).clamp(0.0, 1.0);
    final relief = size.height - floor - head;
    // A day in one place is a quiet hill to stand on.
    final up = day.walks
        ? (day.altitudeAt(along * day.km) - _low) / _range * relief
        : math.sin(along * math.pi) * relief * .32;
    // Past either end the ground falls away out of the picture.
    final past = math.max(side - x, x - (size.width - side));
    final roughness =
        math.sin(x * .19 + day.number) * .9 + math.sin(x * .067 + day.number * 2) * 1.6;
    return size.height - floor - up + roughness + math.max(0, past) * .16;
  }

  Offset at(double km) => Offset(xAt(km), yAt(xAt(km)));

  late final Path ground = () {
    final path = Path()..moveTo(-2, size.height + 2);
    for (var x = -2.0; x <= size.width + 4; x += 3) {
      path.lineTo(x, yAt(x));
    }
    return path
      ..lineTo(size.width + 4, size.height + 2)
      ..close();
  }();

  /// The line itself between two places.
  Path line(double fromKm, double toKm) {
    final from = xAt(fromKm), to = xAt(toKm);
    final path = Path()..moveTo(from, yAt(from));
    for (var x = from; x < to; x += 3) {
      path.lineTo(x, yAt(x));
    }
    return path..lineTo(to, yAt(to));
  }
}
