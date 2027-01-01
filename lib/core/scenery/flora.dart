import 'dart:math' as math;
import 'dart:ui';

import 'light.dart';
import 'noise.dart';
import 'scene_spec.dart';

/// A group of plants flattened into a few paths, so a whole forest is three
/// draw calls.
class Grove {
  Grove({required this.material, this.depth = 0, this.snowy = false});

  final Color material;
  final double depth;
  final bool snowy;
  final Path _body = Path();
  final Path _light = Path();
  final Path _snow = Path();
  final Path _bloom = Path();
  final Path _trunk = Path();
  Color _bloomColor = Matter.buransh;

  void conifer(Offset foot, double h, Noise n) {
    final w = h * n.range(.34, .44);
    const tiers = 6;
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i < tiers; i++) {
      final t = (i + 1) / tiers;
      final y = foot.dy - h + h * (.10 + t * .82);
      final half = w / 2 * math.pow(t, .85) * n.range(.88, 1.08);
      left
        ..add(Offset(foot.dx - half, y))
        ..add(Offset(foot.dx - half * .48, y - h * .035));
      right
        ..add(Offset(foot.dx + half, y + h * .006))
        ..add(Offset(foot.dx + half * .48, y - h * .035));
    }
    final tip = Offset(foot.dx, foot.dy - h);
    _trunk.addRect(
      Rect.fromLTWH(foot.dx - h * .018, foot.dy - h * .1, h * .036, h * .11),
    );
    _body
      ..moveTo(tip.dx, tip.dy)
      ..addPolygonFrom(right)
      ..addPolygonFrom(left.reversed)
      ..close();
    _light
      ..moveTo(tip.dx, tip.dy)
      ..addPolygonFrom(left)
      ..lineTo(foot.dx, left.last.dy)
      ..close();
    if (snowy) {
      for (var i = 1; i < tiers; i++) {
        final l = left[i * 2], r = right[i * 2];
        final y = l.dy - h * .012;
        _snow
          ..moveTo(l.dx + w * .02, l.dy)
          ..quadraticBezierTo(
            foot.dx - w * .1,
            y - h * .07,
            foot.dx,
            y - h * .085,
          )
          ..quadraticBezierTo(
            foot.dx + w * .1,
            y - h * .07,
            r.dx - w * .02,
            r.dy,
          )
          ..quadraticBezierTo(
            foot.dx + w * .08,
            y - h * .025,
            foot.dx,
            y - h * .018,
          )
          ..quadraticBezierTo(
            foot.dx - w * .08,
            y - h * .025,
            l.dx + w * .02,
            l.dy,
          )
          ..close();
      }
    }
  }

  /// A broad crown built in three tiers of foliage, widest low down, the way
  /// an oak or a buransh grows on a slope.
  void round(Offset foot, double h, Noise n, {bool bloom = false}) {
    final lean = n.range(-.06, .06) * h;
    _trunk
      ..moveTo(foot.dx - h * .032, foot.dy)
      ..quadraticBezierTo(
        foot.dx - h * .01,
        foot.dy - h * .2,
        foot.dx + lean - h * .018,
        foot.dy - h * .5,
      )
      ..lineTo(foot.dx + lean + h * .018, foot.dy - h * .5)
      ..quadraticBezierTo(
        foot.dx + h * .02,
        foot.dy - h * .2,
        foot.dx + h * .04,
        foot.dy,
      )
      ..close();
    for (final (lift, spread, puffs, size) in const [
      (.34, .36, 6, .135),
      (.55, .30, 5, .150),
      (.76, .16, 3, .145),
    ]) {
      for (var i = 0; i < puffs; i++) {
        final t = puffs == 1 ? .5 : i / (puffs - 1);
        final c = Offset(
          foot.dx +
              lean * lift +
              lerp(-spread, spread, t) * h * n.range(.86, 1.1),
          foot.dy -
              h * (lift + .07 * math.sin(t * math.pi) + n.range(-.03, .03)),
        );
        final r = h * size * n.range(.85, 1.2);
        _body.addOval(
          Rect.fromCenter(center: c, width: r * 2.3, height: r * 1.8),
        );
        _light.addOval(
          Rect.fromCenter(
            center: c + Offset(-r * .22, -r * .34),
            width: r * 1.5,
            height: r * .95,
          ),
        );
        if (bloom) {
          for (var b = 0; b < 3; b++) {
            final p = c + Offset(n.range(-r, r) * .9, n.range(-r, r * .6) * .8);
            _bloom.addOval(
              Rect.fromCircle(center: p, radius: h * n.range(.016, .028)),
            );
          }
        }
      }
    }
  }

  void bamboo(Offset foot, double h, Noise n) {
    final stalks = 5 + (n.next() * 4).floor();
    for (var i = 0; i < stalks; i++) {
      final lean = n.range(-.34, .34) * h;
      final tip = foot + Offset(lean, -h * n.range(.7, 1));
      final w = h * .012;
      _trunk
        ..moveTo(foot.dx - w, foot.dy)
        ..quadraticBezierTo(
          foot.dx + lean * .15,
          foot.dy - h * .6,
          tip.dx,
          tip.dy,
        )
        ..quadraticBezierTo(
          foot.dx + lean * .15 + w * 2,
          foot.dy - h * .6,
          foot.dx + w,
          foot.dy,
        )
        ..close();
      for (var k = 0; k < 7; k++) {
        final t = n.range(.45, 1);
        final p = Offset(
          lerp(foot.dx, tip.dx, t * t),
          lerp(foot.dy, tip.dy, t),
        );
        final dir = n.next() > .5 ? 1.0 : -1.0;
        final len = h * n.range(.08, .16);
        (k.isEven ? _body : _light)
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(
            p.dx + dir * len * .5,
            p.dy - len * .12,
            p.dx + dir * len,
            p.dy + len * .42,
          )
          ..quadraticBezierTo(
            p.dx + dir * len * .4,
            p.dy + len * .22,
            p.dx,
            p.dy,
          )
          ..close();
      }
    }
  }

  void palm(Offset foot, double h, Noise n) {
    final lean = n.range(-.16, .16) * h;
    final top = foot + Offset(lean, -h);
    final w = h * .022;
    _trunk
      ..moveTo(foot.dx - w * 1.4, foot.dy)
      ..quadraticBezierTo(
        foot.dx + lean * .2,
        foot.dy - h * .5,
        top.dx - w * .6,
        top.dy,
      )
      ..lineTo(top.dx + w * .6, top.dy)
      ..quadraticBezierTo(
        foot.dx + lean * .2 + w * 2,
        foot.dy - h * .5,
        foot.dx + w * 1.4,
        foot.dy,
      )
      ..close();
    const fronds = 9;
    for (var i = 0; i < fronds; i++) {
      final a = -math.pi * (.02 + i / (fronds - 1) * .96);
      final len = h * n.range(.32, .42);
      final end =
          top + Offset(math.cos(a) * len, math.sin(a) * len * .5 + len * .34);
      final mid =
          top +
          Offset(math.cos(a) * len * .55, math.sin(a) * len * .62 - len * .04);
      (i.isEven ? _body : _light)
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy)
        ..quadraticBezierTo(
          mid.dx,
          mid.dy + len * .2,
          top.dx,
          top.dy + h * .012,
        )
        ..close();
    }
  }

  void flowers(Rect area, Noise n, int count, double scale, Color color) {
    _bloomColor = color;
    for (var i = 0; i < count; i++) {
      final t = math.pow(n.next(), .8).toDouble();
      final y = lerp(area.top, area.bottom, t);
      final x = lerp(area.left, area.right, n.next());
      _bloom.addOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: scale * (.35 + t),
          height: scale * (.26 + t * .8),
        ),
      );
    }
  }

  void paint(Canvas canvas, Light light) {
    final flip = light.side > 0;
    canvas.drawPath(_trunk, Paint()..color = light.shaded(Matter.wood, depth));
    canvas.drawPath(_body, Paint()..color = light.shaded(material, depth));
    canvas.drawPath(
      _light,
      Paint()
        ..color = light.lit(material, depth).withValues(alpha: flip ? .35 : .9),
    );
    if (snowy) {
      canvas.drawPath(
        _snow,
        Paint()..color = light.flat(Matter.snow, depth * .8),
      );
    }
    canvas.drawPath(
      _bloom,
      Paint()..color = light.flat(_bloomColor, depth * .5),
    );
  }

  static Color materialOf(Flora f) => switch (f) {
    Flora.conifer => Matter.conifer,
    Flora.bamboo => Matter.bamboo,
    Flora.palm => const Color(0xFF5B8F45),
    Flora.rhododendron => const Color(0xFF3E6B4C),
    _ => Matter.broadleaf,
  };
}

extension on Path {
  void addPolygonFrom(Iterable<Offset> points) {
    for (final p in points) {
      lineTo(p.dx, p.dy);
    }
  }
}
