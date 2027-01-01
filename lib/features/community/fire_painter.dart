import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/theme/palette.dart';
import '../../domain/role.dart';
import 'fire.dart';
import 'sitter.dart';

/// Where the fire stands in its picture, and how large it is drawn.
///
/// Open, it burns in the middle of the camp. As the header closes it shrinks
/// into a small flame beside the title.
class FirePlace {
  const FirePlace({required this.foot, required this.unit, this.camp = 1});

  /// The middle of the wood pile, on the ground.
  final Offset foot;

  /// Pixels for one flame height at full size.
  final double unit;

  /// 1 with stones, wood and people around it, 0 a flame on its own.
  final double camp;

  Offset toFire(Offset point) => Offset((point.dx - foot.dx) / unit, (foot.dy - point.dy) / unit);
}

/// Paints the campfire: glow, ring of stones, wood, flames, sparks, and the
/// people who sit around it.
class FirePainter extends CustomPainter {
  FirePainter({required this.fire, required this.place, this.caps = const []})
    : super(repaint: fire);

  final Fire fire;
  final FirePlace place;

  /// The caps of the people around the fire, nearest first, left and right in
  /// turn.
  final List<Role> caps;

  @override
  void paint(Canvas canvas, Size size) {
    final flicker = .86 + .14 * math.sin(fire.time * 11) * math.sin(fire.time * 7.3 + 1);
    final glow = fire.glow * flicker;
    canvas
      ..save()
      ..translate(place.foot.dx, place.foot.dy)
      ..scale(place.unit);
    if (place.camp > 0) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, place.camp));
      _light(canvas, glow);
      _ring(canvas, glow, behind: true);
      for (final (i, cap) in caps.indexed.toList().reversed) {
        _sit(canvas, i, cap, glow);
      }
      _wood(canvas, glow, behind: true);
      canvas.restore();
    }
    _flames(canvas);
    if (place.camp > 0) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, place.camp));
      _wood(canvas, glow, behind: false);
      _ring(canvas, glow, behind: false);
      canvas.restore();
    }
    _sparks(canvas);
    canvas.restore();
  }

  /// Warm light on the ground and in the air.
  void _light(Canvas canvas, double glow) {
    Paint round(double radius, double strength) => Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFF9A3D).withValues(alpha: strength * glow),
          const Color(0xFFE2541B).withValues(alpha: strength * .38 * glow),
          const Color(0x00C63A10),
        ],
        stops: const [0, .42, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    canvas
      ..save()
      ..translate(0, -.34)
      ..drawCircle(Offset.zero, 1.5, round(1.5, .42))
      ..restore()
      ..save()
      ..translate(0, .03)
      ..scale(1, .2)
      ..drawCircle(Offset.zero, 1.45, round(1.45, .85))
      ..restore();
  }

  void _sit(Canvas canvas, int i, Role cap, double glow) {
    final left = i.isEven;
    final row = i ~/ 2;
    // The further out, the further back in the circle.
    final x = .60 + row * .32;
    final lift = .01 + row * .055;
    final height = .56 - row * .045;
    canvas
      ..save()
      ..translate(left ? -x : x, -lift);
    if (!left) canvas.scale(-1, 1);
    canvas.scale(height);
    Sitter(
      cap: cap.cap,
      coat: Sitter.coats[i % Sitter.coats.length],
      mug: i % 3 == 1,
    ).paint(canvas, warmth: glow * (1 - row * .16), time: fire.time + i * 1.7);
    canvas.restore();
  }

  // Stones

  static final List<_Stone> _stones = [
    for (var i = 0; i < 11; i++) _Stone(i / 11 * 2 * math.pi + .16, i),
  ];

  void _ring(Canvas canvas, double glow, {required bool behind}) {
    for (final stone in _stones) {
      if (stone.behind == behind) stone.paint(canvas, glow);
    }
  }

  // Wood

  void _wood(Canvas canvas, double glow, {required bool behind}) {
    if (!behind) {
      _log(canvas, const Offset(-.21, .03), const Offset(.24, .002), .08, glow);
      return;
    }
    // Embers under the wood.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -.015), width: .5, height: .11),
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(const Color(0xFFFF7A1F), const Color(0xFFFFD27A), fire.breath)!,
            const Color(0xFFB8330F),
            const Color(0xFF3A1710),
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCenter(center: Offset.zero, width: .5, height: .11)),
    );
    _log(canvas, const Offset(-.28, -.01), const Offset(.17, -.16), .072, glow);
    _log(canvas, const Offset(.29, -.02), const Offset(-.16, -.17), .068, glow);
  }

  void _log(Canvas canvas, Offset a, Offset b, double thick, double glow) {
    final along = b - a;
    final length = along.distance;
    canvas
      ..save()
      ..translate(a.dx, a.dy)
      ..rotate(along.direction);
    final body = Rect.fromLTWH(0, -thick / 2, length, thick);
    final bark = RRect.fromRectAndRadius(body, Radius.circular(thick * .34));
    canvas
      ..drawRRect(bark, Paint()..color = const Color(0xFF3B241B))
      ..save()
      ..clipRRect(bark)
      // The lit upper half, hottest in the middle of the pile.
      ..drawRect(
        Rect.fromLTWH(0, -thick / 2, length, thick * .44),
        Paint()
          ..shader = LinearGradient(
            colors: [
              const Color(0xFF7A4528),
              Color.lerp(const Color(0xFF8A4A26), const Color(0xFFFF8A2E), glow)!,
              const Color(0xFF7A4528),
            ],
          ).createShader(body),
      );
    // Cracks that glow.
    final crack = Paint()
      ..color = Color.lerp(
        const Color(0xFF8E3214),
        const Color(0xFFFFB649),
        glow,
      )!.withValues(alpha: .85)
      ..strokeWidth = thick * .09
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final x = length * (.3 + i * .13);
      canvas.drawLine(
        Offset(x, thick * (.02 + .1 * (i % 2))),
        Offset(x + thick * .5, thick * (.16 - .08 * (i % 2))),
        crack,
      );
    }
    canvas
      ..restore()
      // The sawn end.
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 0), width: thick * .52, height: thick * .96),
        Paint()..color = const Color(0xFFC99565),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 0), width: thick * .26, height: thick * .5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thick * .07
          ..color = const Color(0xFF8C5A38),
      )
      ..restore();
  }

  // Flames

  /// x, half width, height, and where it is in its own dance.
  static const _tongues = <(double, double, double, double)>[
    (0, .19, 1, 0),
    (-.14, .14, .74, 1.9),
    (.15, .135, .66, 3.4),
    (-.245, .085, .44, 4.6),
    (.25, .085, .40, 5.9),
    (.055, .11, .86, 2.6),
    (-.07, .10, .90, 5.1),
  ];

  /// How much of the outer flame each colour fills, from the edge inwards.
  static const _layers = <(double, double, Color, Color)>[
    (1, 1, Color(0xFFF4631D), Color(0xFFDB3A17)),
    (.77, .72, Color(0xFFFF9326), Color(0xFFF56A1C)),
    (.55, .48, Color(0xFFFFC740), Color(0xFFFF9E2C)),
    (.32, .27, Color(0xFFFFF2C8), Color(0xFFFFD45C)),
  ];

  void _flames(Canvas canvas) {
    final high = lerp(.05, 1, fire.height);
    final wide = lerp(.30, 1, math.sqrt(fire.height));
    final wind = math.sin(fire.time * .7) * .10 + math.sin(fire.time * 1.9) * .05;
    for (final (i, (tall, broad, low, top)) in _layers.indexed) {
      final shape = Path();
      for (final (n, (x, half, height, phase)) in _tongues.indexed) {
        // Small fires have fewer tongues.
        final grown = n == 0 ? 1.0 : smoothstep(n * .09, n * .09 + .3, fire.height + .12);
        if (grown <= 0) continue;
        final beat =
            .82 +
            .13 * math.sin(fire.time * (6.1 + n * .7) + phase) +
            .07 * math.sin(fire.time * (11.3 - n * .6) + phase * 2);
        _tongue(
          shape,
          x: x * wide * lerp(.7, 1, broad),
          half: half * broad * wide * grown,
          height: height * tall * high * beat * grown,
          phase: phase + i * .22,
          wind: wind,
        );
      }
      canvas.drawPath(
        shape,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [low, top],
            stops: const [.15, 1],
          ).createShader(Rect.fromLTRB(-.5, -high * tall, .5, .03)),
      );
    }
    _licks(canvas, high, wide, wind);
  }

  /// One tongue: full near the wood, then narrowing to a tip that trails
  /// behind the waves running up it.
  void _tongue(
    Path out, {
    required double x,
    required double half,
    required double height,
    required double phase,
    required double wind,
  }) {
    const steps = 12;
    final t = fire.time;
    Offset at(double y, double side) {
      final sway =
          (math.sin(t * 4.6 - y * 4.2 + phase) * .17 +
              math.sin(t * 7.9 - y * 7.4 + phase * 1.7) * .07 +
              wind * y) *
          math.pow(y, 1.35);
      final body = math.pow(1 - y, 1.38) * (1 + 2.5 * y) * lerp(.66, 1, smoothstep(0, .22, y));
      return Offset(x + sway * height * .8 + side * half * body, .02 - y * height);
    }

    final outline = [
      for (var i = 0; i <= steps; i++) at(i / steps, -1),
      for (var i = steps - 1; i >= 0; i--) at(i / steps, 1),
    ];
    final start = Offset.lerp(outline.last, outline.first, .5)!;
    out.moveTo(start.dx, start.dy + half * .22);
    for (var i = 0; i < outline.length - 1; i++) {
      final next = Offset.lerp(outline[i], outline[i + 1], .5)!;
      // Keep the tip sharp; round everything else.
      i == steps
          ? out.lineTo(outline[i].dx, outline[i].dy)
          : out.quadraticBezierTo(outline[i].dx, outline[i].dy, next.dx, next.dy);
    }
    out
      ..quadraticBezierTo(outline.last.dx, outline.last.dy, start.dx, start.dy + half * .22)
      ..close();
  }

  /// Tips that tear off and burn out on the way up.
  void _licks(Canvas canvas, double high, double wide, double wind) {
    for (var i = 0; i < 4; i++) {
      final p = (fire.time * (.62 + i * .07) + i * .29) % 1;
      final life = math.sin(p * math.pi);
      final size = .052 * (1 - p * .55) * (.4 + .6 * high);
      final x =
          (math.sin(i * 2.4 + (fire.time * .62 + i).floor()) * .16 * wide) +
          (math.sin(fire.time * 3 + i * 2 - p * 4) * .05 + wind * .8) * high;
      final y = high * lerp(.74, 1.34, p);
      final lick = Path()
        ..moveTo(x, -y - size * 2.1)
        ..quadraticBezierTo(x + size * .95, -y - size * .3, x + size * .25, -y + size * .55)
        ..quadraticBezierTo(x - size * 1.1, -y + size * .2, x, -y - size * 2.1)
        ..close();
      canvas.drawPath(
        lick,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFF9A2E),
            const Color(0xFFD93616),
            p,
          )!.withValues(alpha: clamp01(life * 1.5)),
      );
    }
  }

  void _sparks(Canvas canvas) {
    final dot = Paint()..blendMode = BlendMode.plus;
    for (final s in fire.sparks) {
      final heat = s.heat;
      final color = heat > .6
          ? Color.lerp(const Color(0xFFFFB13D), const Color(0xFFFFF3C9), (heat - .6) / .4)!
          : Color.lerp(const Color(0xFF9E2A0C), const Color(0xFFFFB13D), heat / .6)!;
      final twinkle = .75 + .25 * math.sin(s.age * 30 + s.life * 20);
      final at = Offset(s.x, -s.y);
      final radius = s.size * (.45 + .55 * heat);
      canvas
        ..drawCircle(at, radius * 3, dot..color = color.withValues(alpha: .07 * heat))
        ..drawCircle(at, radius * 1.9, dot..color = color.withValues(alpha: .13 * heat))
        // A fast one leaves a short streak.
        ..drawLine(
          at,
          at - Offset(s.vx, -s.vy) * .03,
          Paint()
            ..blendMode = BlendMode.plus
            ..strokeCap = StrokeCap.round
            ..strokeWidth = radius * 1.35
            ..color = color.withValues(alpha: clamp01(heat * 1.6) * twinkle),
        );
    }
  }

  @override
  bool shouldRepaint(FirePainter old) =>
      old.fire != fire ||
      old.place.foot != place.foot ||
      old.place.unit != place.unit ||
      old.place.camp != place.camp ||
      old.caps != caps;
}

/// A stone in the ring, with one face towards the fire.
class _Stone {
  _Stone(double angle, int seed)
    : at = Offset(math.cos(angle) * .47, math.sin(angle) * .085 + .045),
      behind = math.sin(angle) < 0 {
    final random = math.Random(seed * 7 + 3);
    final w = .085 + random.nextDouble() * .035, h = .065 + random.nextDouble() * .03;
    Offset p(double x, double y) => Offset(x * w + (random.nextDouble() - .5) * w * .22, y * h);
    final a = p(-.95, .1), b = p(-.55, -.85), c = p(.25, -1), d = p(.9, -.3);
    final e = p(.8, .42), f = p(-.75, .48), mid = p(.05, -.25);
    _whole = Path()..addPolygon([a, b, c, d, e, f], true);
    _top = Path()..addPolygon([b, c, mid, a], true);
    _left = Path()..addPolygon([a, mid, f], true);
    _right = Path()..addPolygon([mid, c, d, e], true);
  }

  final Offset at;
  final bool behind;
  late final Path _whole, _top, _left, _right;

  void paint(Canvas canvas, double glow) {
    Color lit(double share) =>
        Color.lerp(const Color(0xFF2B3346), const Color(0xFFD9793F), clamp01(glow * share))!;
    // The face that looks at the flames.
    final inner = at.dx > 0 ? _left : _right;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..drawPath(_whole, Paint()..color = lit(behind ? .34 : .10))
      ..drawPath(_top, Paint()..color = lit(behind ? .55 : .42))
      ..drawPath(inner, Paint()..color = lit(behind ? .85 : .5))
      ..restore();
  }
}
