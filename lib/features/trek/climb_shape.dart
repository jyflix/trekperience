import 'dart:math' as math;
import 'dart:ui';

import '../../core/scenery/noise.dart';
import 'walk_plan.dart';

/// The climb as a hill of a given size. Worked out once and then only
/// painted, because it stays on screen while the page scrolls.
class ClimbShape {
  ClimbShape(this.plan, this.size, {required double head, required double foot, int seed = 1})
    : base = size.height - foot {
    final heights = [for (var i = 0; i <= _steps; i++) plan.altitudeAt(plan.km * i / _steps)];
    final low = heights.reduce(math.min), high = heights.reduce(math.max);
    // Flat walks should look flat: never stretch less than 400 m to full height.
    final span = math.max(400.0, high - low);
    _low = low;
    _perMetre = (base - head) * .9 / span;
    _lift = (base - head) * .1;

    for (var i = 0; i <= _steps; i++) {
      final p = Offset(x(plan.km * i / _steps), _y(heights[i]));
      i == 0 ? line.moveTo(p.dx, p.dy) : line.lineTo(p.dx, p.dy);
    }
    final first = _y(heights.first), last = _y(heights.last);
    hill
      ..moveTo(0, size.height)
      ..lineTo(0, first + 5)
      ..quadraticBezierTo(margin * .5, first + 1, margin, first)
      ..extendWithPath(line, Offset.zero)
      ..quadraticBezierTo(size.width - margin * .5, last + 1, size.width, last + 5)
      ..lineTo(size.width, size.height)
      ..close();

    final noise = Noise(seed);
    far.moveTo(0, size.height);
    for (var i = 0; i <= 60; i++) {
      final u = i / 60;
      final rise = noise.layered(u * 5 + 3, octaves: 3);
      far.lineTo(u * size.width, base - (base - head) * (.25 + .62 * rise));
    }
    far
      ..lineTo(size.width, size.height)
      ..close();
  }

  final WalkPlan plan;
  final Size size;

  /// Where the hill stands.
  final double base;

  /// The trail itself, and the ground under it.
  final line = Path();
  final hill = Path();

  /// Another ridge, further off.
  final far = Path();

  static const _steps = 150;

  /// Room at either end, so that the walker never touches the edge.
  static const margin = 26.0;

  late final double _low;
  late final double _perMetre;
  late final double _lift;

  /// Where words of this width have the most sky under them: -1 at the left
  /// end, 0 in the middle, 1 at the right. On the left, unless that is plainly
  /// worse, because that is where people look first.
  double clearestSide(double width) {
    double roomFrom(double left) =>
        [for (var i = 0; i <= 12; i++) at(km(left + width * i / 12)).dy].reduce(math.min);
    final left = roomFrom(margin);
    final right = roomFrom(size.width - margin - width);
    final middle = roomFrom((size.width - width) / 2);
    if (left + 6 >= math.max(right, middle)) return -1;
    return right >= middle ? 1 : 0;
  }

  double x(double km) => margin + (plan.km <= 0 ? 0 : km / plan.km) * (size.width - margin * 2);

  double km(double x) => clamp01((x - margin) / (size.width - margin * 2)) * plan.km;

  double _y(double altitudeM) => base - _lift - (altitudeM - _low) * _perMetre;

  /// The point on the trail after [km].
  Offset at(double km) => Offset(x(km), _y(plan.altitudeAt(km)));
}
