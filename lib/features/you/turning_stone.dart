import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/milestone.dart';

/// A milestone cut from a real slab. Push it with a finger and it turns; let go
/// and it swings round to the nearer face. A tap turns it over.
class TurningStone extends StatefulWidget {
  const TurningStone({
    required this.cap,
    required this.width,
    required this.front,
    required this.back,
    required this.frontLabel,
    required this.backLabel,
    this.frontCap,
    this.backCap,
    this.onLongPress,
    this.seed = 3,
    super.key,
  });

  final Color cap;
  final double width;
  final Widget front, back;
  final Widget? frontCap, backCap;

  /// What each face says, for people who hear it.
  final String frontLabel, backLabel;
  final VoidCallback? onLongPress;
  final int seed;

  static const aspect = 1.3;

  /// How much grass shows below the foot, as a share of the width.
  static const _grass = .09;

  static double heightFor(double width) => width * (aspect + _grass);

  @override
  State<TurningStone> createState() => _TurningStoneState();
}

class _TurningStoneState extends State<TurningStone> with SingleTickerProviderStateMixin {
  /// It rests a little sideways, so that the edge of the slab shows.
  static const _rest = .19;

  static final _swing = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 950),
    bounce: .34,
  );

  late final _turn = AnimationController.unbounded(vsync: this, value: _rest);

  /// Half turns from the front. Even numbers show the front.
  int _face = 0;
  bool _hasArrived = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasArrived) return;
    _hasArrived = true;
    // Swinging to rest shows that it can be turned.
    if (!Motion.reduced(context)) {
      _turn.value = _rest - 1.15;
      _swingTo(0);
    }
  }

  void _swingTo(int face, [double velocity = 0]) {
    final goal = _rest + face * math.pi;
    if (face != _face) setState(() => _face = face);
    Motion.reduced(context)
        ? _turn.value = goal
        : _turn.animateWith(SpringSimulation(_swing, _turn.value, goal, velocity));
  }

  void _turnOver() {
    Haptics.tap();
    _swingTo(_face + 1);
  }

  /// Radians for a finger that moved [dx]. The face follows the finger.
  double _angle(double dx) => -dx / widget.width * 1.7;

  void _letGo(DragEndDetails details) {
    final velocity = _angle(details.velocity.pixelsPerSecond.dx).clamp(-14.0, 14.0);
    final face = ((_turn.value + velocity * .22 - _rest) / math.pi).round();
    if (face != _face) Haptics.tap();
    _swingTo(face, velocity);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width, h = w * TurningStone.aspect;
    final isFront = _face.isEven;
    // Built here, not while turning: only their place changes then.
    final front = _Face(
      width: w,
      cap: widget.cap,
      onCap: widget.frontCap,
      seed: widget.seed,
      child: widget.front,
    );
    final back = _Face(
      width: w,
      cap: widget.cap,
      onCap: widget.backCap,
      seed: widget.seed + 8,
      child: widget.back,
    );
    return Semantics(
      button: true,
      label: isFront ? widget.frontLabel : widget.backLabel,
      onTapHint: 'turn it over',
      onTap: _turnOver,
      onLongPress: widget.onLongPress,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _turnOver,
        onLongPress: widget.onLongPress,
        onHorizontalDragUpdate: (drag) => _turn.value += _angle(drag.delta.dx),
        onHorizontalDragEnd: _letGo,
        onHorizontalDragCancel: () => _swingTo(_face),
        child: SizedBox(
          width: w,
          height: TurningStone.heightFor(w),
          child: AnimatedBuilder(
            animation: _turn,
            builder: (_, _) => _Slab(
              angle: _turn.value,
              speed: _turn.isAnimating ? _turn.velocity : 0,
              cap: widget.cap,
              width: w,
              height: h,
              seed: widget.seed,
              front: front,
              back: back,
            ),
          ),
        ),
      ),
    );
  }
}

/// One painted side of the stone, without the grass and the edge that
/// [RoadStone] draws for a stone that stands still.
class _Face extends StatelessWidget {
  const _Face({
    required this.width,
    required this.cap,
    required this.onCap,
    required this.seed,
    required this.child,
  });

  final double width;
  final Color cap;
  final Widget? onCap;
  final int seed;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipPath(
      clipper: ShapeBorderClipper(shape: StoneBorder(foot: width * .05)),
      child: RoadStone(
        cap: cap,
        width: width,
        height: width * TurningStone.aspect,
        planted: false,
        seed: seed,
        onCap: onCap,
        child: child,
      ),
    ),
  );
}

class _Slab extends StatelessWidget {
  const _Slab({
    required this.angle,
    required this.speed,
    required this.cap,
    required this.width,
    required this.height,
    required this.seed,
    required this.front,
    required this.back,
  });

  final double angle, speed, width, height;
  final Color cap;
  final int seed;
  final Widget front, back;

  double get _depth => width * .17;

  /// Where a slice of the slab [z] behind its middle ends up.
  static Matrix4 _pose(double angle, double z) => Matrix4.identity()
    ..setEntry(3, 2, .0011)
    ..rotateY(angle)
    ..translateByDouble(0, 0, z, 1);

  @override
  Widget build(BuildContext context) {
    final facing = math.cos(angle);
    final isFront = facing >= 0;
    final pose = _pose(angle, isFront ? -_depth / 2 : _depth / 2);
    if (!isFront) pose.rotateY(math.pi);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _EdgePainter(
              angle: angle,
              cap: cap,
              height: height,
              depth: _depth,
              night: context.palette.night,
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          width: width,
          height: height,
          child: Transform(
            transform: pose,
            alignment: Alignment.center,
            child: Stack(
              children: [
                isFront ? front : back,
                // A face that turns away from the light goes dark.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: StoneBorder(foot: width * .05),
                        color: const Color(0xFF0B1A24).withValues(alpha: .46 * (1 - facing.abs())),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _GrassPainter(height: height, seed: seed, sway: speed.clamp(-9.0, 9.0)),
            ),
          ),
        ),
      ],
    );
  }
}

/// The thickness of the slab: its outline again and again, from the far side to
/// the near one.
class _EdgePainter extends CustomPainter {
  const _EdgePainter({
    required this.angle,
    required this.cap,
    required this.height,
    required this.depth,
    required this.night,
  });

  final double angle, height, depth;
  final Color cap;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cos = math.cos(angle), sin = math.sin(angle);
    final shade = w * (cos.abs() * 1.2 + sin.abs() * .5);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * .52, height + w * .012), width: shade, height: w * .13),
      Paint()..color = const Color(0xFF071219).withValues(alpha: night ? .42 : .2),
    );

    final shape = StoneBorder(foot: w * .05).getOuterPath(Rect.fromLTWH(0, 0, w, height));
    final paintDark = Color.lerp(cap, const Color(0xFF101D26), .36)!;
    final stoneDark = Color.lerp(StonePaint.white, const Color(0xFF1E2C36), .42)!;
    final edge = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(cap, Colors.white, .06)!, paintDark, stoneDark, stoneDark],
        stops: const [0, .355, .365, 1],
      ).createShader(Rect.fromLTWH(0, 0, w, height));
    final slices = (depth * sin.abs() / 1.1).ceil().clamp(1, 40);
    final far = cos >= 0 ? depth / 2 : -depth / 2;
    for (var i = 0; i < slices; i++) {
      canvas
        ..save()
        ..translate(w / 2, height / 2)
        ..transform(_Slab._pose(angle, far * (1 - 2 * i / slices)).storage)
        ..translate(-w / 2, -height / 2)
        ..drawPath(shape, edge)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.angle != angle || old.cap != cap || old.height != height || old.night != night;
}

/// Grass around the foot. It bends with the stone.
class _GrassPainter extends CustomPainter {
  const _GrassPainter({required this.height, required this.seed, required this.sway});

  final double height, sway;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final random = math.Random(seed * 17 + 1);
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 30; i++) {
      final side = i.isEven ? -1 : 1;
      final inward = math.pow(random.nextDouble(), 1.6).toDouble();
      final x = w * .5 + side * (w * .60 - inward * w * .34);
      final tall = w * (.05 + random.nextDouble() * .11);
      blade
        ..strokeWidth = math.max(1, w * .012)
        ..color = Color.lerp(
          const Color(0xFF5E7F42),
          const Color(0xFFA9B45E),
          random.nextDouble(),
        )!;
      final lean = ((random.nextDouble() - .5) * .9 - sway * .09) * tall;
      final foot = height + w * .03;
      canvas.drawPath(
        Path()
          ..moveTo(x, foot)
          ..quadraticBezierTo(x + lean * .2, foot - tall * .55, x + lean, foot - tall),
        blade,
      );
    }
  }

  @override
  bool shouldRepaint(_GrassPainter old) =>
      old.sway != sway || old.height != height || old.seed != seed;
}
