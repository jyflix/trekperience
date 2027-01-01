import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01;

/// How somebody sits who feels the way the answers say, each 0 to 1.
@immutable
class Posture {
  const Posture({this.head = 0, this.stomach = 0, this.slump = 0, this.sway = 0});

  final double head, stomach, slump, sway;

  static Posture lerp(Posture a, Posture b, double t) => Posture(
    head: lerpDouble(a.head, b.head, t)!,
    stomach: lerpDouble(a.stomach, b.stomach, t)!,
    slump: lerpDouble(a.slump, b.slump, t)!,
    sway: lerpDouble(a.sway, b.sway, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is Posture &&
      other.head == head &&
      other.stomach == stomach &&
      other.slump == slump &&
      other.sway == sway;

  @override
  int get hashCode => Object.hash(head, stomach, slump, sway);
}

/// A trekker on a rock, breathing slowly. Each answer goes into the body: a hand
/// to the head, an arm over the stomach, a back that gives way.
class Sitter extends StatefulWidget {
  const Sitter({required this.posture, required this.light, this.height = 118, super.key});

  final Posture posture;
  final Light light;
  final double height;

  @override
  State<Sitter> createState() => _SitterState();
}

class _SitterState extends State<Sitter> with TickerProviderStateMixin {
  /// One breath in and out. Slow on purpose: people breathe along.
  late final _breath = AnimationController(vsync: this, duration: const Duration(seconds: 5));
  late final _move = AnimationController(vsync: this, duration: Motion.grand, value: 1);
  late final _eased = CurvedAnimation(parent: _move, curve: Motion.cross);
  late Posture _from = widget.posture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _breath.stop() : _breath.repeat();
  }

  @override
  void didUpdateWidget(Sitter old) {
    super.didUpdateWidget(old);
    if (old.posture == widget.posture) return;
    _from = Posture.lerp(_from, old.posture, _eased.value);
    Motion.reduced(context) ? _move.value = 1 : _move.forward(from: 0);
  }

  @override
  void dispose() {
    _eased.dispose();
    _move.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.height * 1.1, widget.height),
        painter: _SitterPainter(
          from: _from,
          to: widget.posture,
          move: _eased,
          breath: _breath,
          light: widget.light,
        ),
      ),
    ),
  );
}

class _SitterPainter extends CustomPainter {
  _SitterPainter({
    required this.from,
    required this.to,
    required this.move,
    required this.breath,
    required this.light,
  }) : super(repaint: Listenable.merge([move, breath]));

  final Posture from, to;
  final Animation<double> move, breath;
  final Light light;

  static const _torso = 37.0, _upper = 20.0, _fore = 19.0;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Posture.lerp(from, to, move.value);
    final phase = breath.value * 2 * math.pi;
    final air = (1 - math.cos(phase)) / 2;
    canvas
      ..save()
      ..translate(size.width * .46, size.height * .72)
      ..scale(size.height / 104);

    _rock(canvas);

    const hip = Offset(-2, -7);
    final lean =
        .04 +
        .62 * p.slump +
        .2 * p.stomach +
        .1 * p.head +
        p.sway * .16 * math.sin(phase) -
        .03 * air;
    final shoulder = hip + Offset(math.sin(lean), -math.cos(lean)) * (_torso + 1.4 * air);
    final nod = lean + .05 + .55 * p.head + .3 * p.slump;
    final head = shoulder + Offset(math.sin(nod), -math.cos(nod)) * 15;

    // The far arm: on the knee, or over the stomach.
    const knee = Offset(23, -9);
    final belly = Offset.lerp(hip, shoulder, .42)! + const Offset(11, 2);
    _arm(canvas, shoulder, Offset.lerp(const Offset(19, -12), belly, p.stomach)!, far: true);

    _leg(canvas, hip, const Offset(21, -7), const Offset(19, 25), far: true);
    _leg(canvas, hip, knee, const Offset(27, 27));

    canvas.drawLine(
      hip + const Offset(0, -2),
      shoulder,
      Paint()
        ..color = light.lit(const Color(0xFFD92F45))
        ..strokeWidth = 19
        ..strokeCap = StrokeCap.round,
    );
    // A scarf, so that the head sits on something.
    canvas.drawCircle(
      Offset.lerp(shoulder, head, .42)!,
      6.6,
      Paint()..color = light.lit(const Color(0xFF2F6FB0)),
    );
    canvas
      ..save()
      ..translate(head.dx, head.dy)
      ..rotate(nod)
      ..drawCircle(Offset.zero, 9.4, Paint()..color = light.lit(const Color(0xFF9A6A4B)))
      ..drawCircle(const Offset(8.8, 1.5), 1.9, Paint()..color = light.lit(const Color(0xFF9A6A4B)))
      ..drawArc(
        Rect.fromCircle(center: const Offset(-.6, -1.4), radius: 10.4),
        math.pi * 1.02,
        math.pi,
        true,
        Paint()..color = light.lit(const Color(0xFFFFC426)),
      )
      ..drawLine(
        const Offset(-10.4, -1.2),
        const Offset(9.2, -1.8),
        Paint()
          ..color = light.lit(const Color(0xFFE09A12))
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(const Offset(-.6, -13), 3, Paint()..color = light.lit(const Color(0xFFFFF3D0)))
      ..restore();

    // The near arm: on the knee, on the rock when dizzy, or at the forehead.
    final brow = head + Offset(math.cos(nod), math.sin(nod)) * 8.4 + const Offset(0, -2);
    final rest = Offset.lerp(const Offset(24, -14), const Offset(-21, 0), clamp01(p.sway * 1.4))!;
    _arm(canvas, shoulder, Offset.lerp(rest, brow, clamp01(p.head * 1.5))!);

    _puff(canvas, head + Offset(math.cos(nod), math.sin(nod)) * 13 + const Offset(0, 4));
    canvas.restore();
  }

  void _rock(Canvas canvas) {
    final rock = Path()
      ..moveTo(-33, 33)
      ..lineTo(-29, 8)
      ..quadraticBezierTo(-26, 0, -17, -1)
      ..lineTo(9, -1)
      ..quadraticBezierTo(15, 0, 16, 7)
      ..lineTo(21, 33)
      ..close();
    canvas
      ..drawPath(rock, Paint()..color = light.lit(const Color(0xFF8C97A0)))
      ..save()
      ..clipPath(rock)
      ..drawPath(
        Path()
          ..moveTo(-40, 40)
          ..lineTo(-12, 40)
          ..lineTo(-20, 12)
          ..lineTo(-14, -4)
          ..lineTo(-40, -4)
          ..close(),
        Paint()..color = light.lit(const Color(0xFF6E7A84)),
      )
      ..restore();
  }

  void _leg(Canvas canvas, Offset hip, Offset knee, Offset foot, {bool far = false}) {
    final color = light.lit(far ? const Color(0xFF26323C) : const Color(0xFF354654));
    final boot = light.lit(far ? const Color(0xFF4E3520) : const Color(0xFF6B4729));
    canvas
      ..drawPath(
        Path()
          ..moveTo(hip.dx, hip.dy)
          ..lineTo(knee.dx, knee.dy)
          ..lineTo(foot.dx, foot.dy - 5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(foot.dx - 6, foot.dy - 6, 17, 9),
          const Radius.circular(3.6),
        ),
        Paint()..color = boot,
      );
  }

  /// Two bones from the shoulder to the hand. The elbow goes where it must.
  void _arm(Canvas canvas, Offset shoulder, Offset hand, {bool far = false}) {
    final at = shoulder + const Offset(0, 4);
    var way = hand - at;
    final reach = _upper + _fore - .5;
    if (way.distance > reach) way = way / way.distance * reach;
    final d = math.max(4.0, way.distance);
    final bend = math.acos(
      ((_upper * _upper + d * d - _fore * _fore) / (2 * _upper * d)).clamp(-1.0, 1.0),
    );
    final elbow = at + Offset.fromDirection(way.direction + bend, _upper);
    final end = at + way;
    canvas
      ..drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo(elbow.dx, elbow.dy)
          ..lineTo(end.dx, end.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = light.lit(far ? const Color(0xFF9E1F31) : const Color(0xFFB92539)),
      )
      ..drawCircle(end, 4.2, Paint()..color = light.lit(const Color(0xFF9A6A4B)));
  }

  /// Breath in cold air, once with every breath out.
  void _puff(Canvas canvas, Offset mouth) {
    final t = (breath.value - .5) / .42;
    if (t <= 0 || t >= 1) return;
    final fog = Paint()..color = Colors.white.withValues(alpha: .5 * math.sin(t * math.pi));
    for (final (dx, dy, r) in const [(0.0, 0.0, 2.4), (5.0, -1.6, 3.4), (11.0, -2.0, 2.6)]) {
      canvas.drawCircle(
        mouth + Offset(dx, dy) * (.6 + t) + Offset(4 * t, -3 * t),
        r * (.6 + t),
        fog,
      );
    }
  }

  @override
  bool shouldRepaint(_SitterPainter old) =>
      old.from != from || old.to != to || old.light != light || old.move != move;
}

/// Two people on their way down, close together. The one who is ill carries
/// nothing.
class GoingDown extends StatefulWidget {
  const GoingDown({required this.light, this.height = 74, super.key});

  final Light light;
  final double height;

  @override
  State<GoingDown> createState() => _GoingDownState();
}

class _GoingDownState extends State<GoingDown> with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(vsync: this, duration: const Duration(seconds: 16));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _walk.value = .45;
    } else if (!_walk.isAnimating && _walk.value == 0) {
      _walk.forward();
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, widget.height),
        painter: _DownPainter(_walk, widget.light, widget.height),
      ),
    ),
  );
}

class _DownPainter extends CustomPainter {
  _DownPainter(this.walk, this.light, this.tall) : super(repaint: walk);

  final Animation<double> walk;
  final Light light;
  final double tall;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutSine.transform(walk.value);
    final x = lerpDouble(size.width * .95, size.width * .3, t)!;
    final y = size.height + lerpDouble(2, 15, t)!;
    final stride = t * 46;
    Landmarks.trekker(
      canvas,
      light,
      Offset(x, y),
      tall * .97,
      stride + .6,
      jacket: const Color(0xFF2F6FB0),
      pack: const Color(0xFF2F6FB0),
      faceRight: false,
    );
    Landmarks.trekker(canvas, light, Offset(x + tall * .3, y), tall, stride, faceRight: false);
  }

  @override
  bool shouldRepaint(_DownPainter old) => old.light != light || old.tall != tall;
}
