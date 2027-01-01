import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';
import 'walker_badge.dart';

/// One of the group and how they stand: [amountInr] is what comes back to them,
/// or what they owe when it is below zero.
typedef RopeMate = ({String name, int amountInr});

/// Money that has just gone from one to the other, by their places on the rope.
/// A new [id] sends it on its way.
typedef RopePayment = ({String id, int from, int to});

/// The group on one rope. Who has paid too much stands high and who owes stands
/// low, so that being even is something to see: the ridge is level.
class LevelRope extends StatefulWidget {
  const LevelRope({required this.mates, required this.scene, this.payment, super.key});

  final List<RopeMate> mates;
  final SceneSpec scene;

  /// The last one that was handed back, if any.
  final RopePayment? payment;

  @override
  State<LevelRope> createState() => _LevelRopeState();
}

class _LevelRopeState extends State<LevelRope> with SingleTickerProviderStateMixin {
  static const _rise = Duration(milliseconds: 1250), _pay = Duration(milliseconds: 1900);

  late final _clock = AnimationController(vsync: this, duration: _rise);

  /// Heights from -1 to 1 at the start and the end of the movement.
  late List<double> _from = List.filled(widget.mates.length, 0);
  late List<double> _to = _heights(widget.mates);

  /// On its way along the rope at the moment.
  RopePayment? _paying;
  bool _begun = false;

  /// What is written under the walkers. It changes when the money arrives.
  late List<RopeMate> _written = widget.mates;

  static List<double> _heights(List<RopeMate> mates) {
    final most = mates.fold(1, (most, mate) => math.max(most, mate.amountInr.abs()));
    return [
      for (final mate in mates)
        // Flattened a little, so that small debts can still be seen.
        mate.amountInr.sign * math.pow(mate.amountInr.abs() / most, .7).toDouble(),
    ];
  }

  @override
  void initState() {
    super.initState();
    _clock.addListener(_arrive);
  }

  void _arrive() {
    if (_written != widget.mates && _clock.value >= _arrival) {
      setState(() => _written = widget.mates);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    Motion.reduced(context) ? _clock.value = 1 : _clock.forward();
  }

  @override
  void didUpdateWidget(LevelRope old) {
    super.didUpdateWidget(old);
    final heights = _heights(widget.mates);
    final payment = widget.payment;
    final paid = payment != null && payment.id != old.payment?.id;
    if (!paid && _same(heights, _to)) {
      if (!_clock.isAnimating || _paying == null) _written = widget.mates;
      return;
    }
    _from = heights.length == _to.length
        ? [for (var i = 0; i < _to.length; i++) lerp(_from[i], _to[i], _level(_clock.value))]
        : List.filled(heights.length, 0);
    _to = heights;
    _paying = paid ? payment : null;
    if (!paid || Motion.reduced(context)) _written = widget.mates;
    if (Motion.reduced(context)) {
      _clock.value = 1;
      return;
    }
    _clock
      ..duration = paid ? _pay : _rise
      ..forward(from: 0).then((_) {
        if (mounted && paid) Haptics.land();
      });
  }

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// When the money is in the other hand, as a share of the movement. The
  /// ground waits for it.
  static const _arrival = .46;

  double _level(double t) =>
      Motion.cross.transform(_paying == null ? t : clamp01((t - _arrival) / (1 - _arrival)));

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final scale = math.min(MediaQuery.textScalerOf(context).scale(1), 1.4);
    return ClipRRect(
      borderRadius: Corners.cardAll,
      child: LayoutBuilder(
        builder: (context, box) {
          final fit = box.maxWidth / (70 * scale);
          // When they do not all fit, half of one shows that there are more.
          final wide = widget.mates.length <= fit
              ? box.maxWidth
              : box.maxWidth / (fit.floor() - .5) * widget.mates.length;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: wide > box.maxWidth ? null : const NeverScrollableScrollPhysics(),
            child: SizedBox(
              width: wide,
              child: ColoredBox(
                color: c.surface,
                child: Column(
                  children: [
                    SizedBox(
                      height: _RopePainter.tall,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ExcludeSemantics(child: Diorama(scene: widget.scene)),
                          RepaintBoundary(
                            child: CustomPaint(
                              painter: _RopePainter(
                                clock: _clock,
                                level: _level,
                                from: _from,
                                to: _to,
                                paying: _paying,
                                light: Light.at(widget.scene.hour, widget.scene.air),
                                c: c,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [for (final mate in _written) Expanded(child: _Mate(mate))],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A name, what it is about, and how much.
class _Mate extends StatelessWidget {
  const _Mate(this.mate);

  final RopeMate mate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (:name, :amountInr) = mate;
    final you = name == 'You';
    final (word, color) = switch (amountInr.sign) {
      1 => (you ? 'get back' : 'gets back', c.good),
      -1 => (you ? 'owe' : 'owes', c.warn),
      _ => (you ? 'are even' : 'is even', c.inkSoft),
    };
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          children: [
            SnugText(name, style: Type.label.ink(context)),
            const SizedBox(height: 1),
            Text(word, textAlign: TextAlign.center, style: Type.small.soft(context)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: RollingNumber(
                amountInr.abs(),
                prefix: '₹',
                style: Type.figure(25, weight: 700).copyWith(color: color, height: 1.1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RopePainter extends CustomPainter {
  _RopePainter({
    required this.clock,
    required this.level,
    required this.from,
    required this.to,
    required this.paying,
    required this.light,
    required this.c,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final double Function(double t) level;
  final List<double> from;
  final List<double> to;
  final RopePayment? paying;
  final Light light;
  final Palette c;

  static const tall = 214.0;

  /// How far someone stands above or below the level, where that is, and how
  /// tall they are.
  static const _swing = 34.0, _even = 158.0, _walker = 54.0;

  @override
  void paint(Canvas canvas, Size size) {
    final n = from.length;
    if (n == 0) return;
    final t = level(clock.value), slot = size.width / n;
    final stands = [
      for (var i = 0; i < n; i++) Offset((i + .5) * slot, _even - _swing * lerp(from[i], to[i], t)),
    ];
    double ground(double x) {
      final at = x / slot - .5;
      if (at <= 0) return stands.first.dy;
      if (at >= n - 1) return stands.last.dy;
      final i = at.floor();
      // Level where they stand, and a slope in between.
      final y = lerp(stands[i].dy, stands[i + 1].dy, smoothstep(.2, .8, at - i));
      return y + math.sin(x * .11) * .7;
    }

    final land = Path()..moveTo(0, ground(0));
    for (var x = 0.0; x <= size.width + 4; x += 4) {
      land.lineTo(x, ground(x));
    }
    canvas.drawPath(
      land
        ..lineTo(size.width + 4, size.height + 1)
        ..lineTo(0, size.height + 1)
        ..close(),
      Paint()..color = c.surface,
    );
    _levelLine(
      canvas,
      size,
      [for (var i = 0; i < n; i++) lerp(from[i], to[i], t).abs()].reduce(math.max),
    );

    final ropes = [for (var i = 0; i < n - 1; i++) _rope(stands[i], stands[i + 1])];
    for (final (width, color) in const [(4.6, Color(0x66101B24)), (2.4, Color(0xFFFFC426))]) {
      final pen = Paint()
        ..color = color
        ..strokeWidth = width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (final rope in ropes) {
        canvas.drawPath(rope, pen);
      }
    }
    for (final (i, foot) in stands.indexed) {
      // They find their feet while the ground moves under them.
      final step = 1.1 + (from[i] - to[i]).abs() * math.sin(t * math.pi) * 2.4;
      Landmarks.trekker(canvas, light, foot.translate(0, 1), _walker, step, jacket: jacketOf(i));
    }
    if (paying case final payment?) _coin(canvas, ropes, payment);
  }

  /// From waist to waist, hanging a little.
  Path _rope(Offset a, Offset b) {
    final from = a.translate(3, -_walker * .47), to = b.translate(-3, -_walker * .47);
    final middle = Offset.lerp(from, to, .5)!.translate(0, 17);
    return Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(middle.dx, middle.dy, to.dx, to.dy);
  }

  /// Where the ground would be if nobody owed anything. Gone once it is.
  void _levelLine(Canvas canvas, Size size, double slope) {
    if (slope < .02) return;
    final pen = Paint()
      ..color = c.inkFaint.withValues(alpha: clamp01(slope * 3))
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var x = 7.0; x < size.width - 4; x += 11) {
      canvas.drawLine(Offset(x, _even), Offset(x + 3.5, _even), pen);
    }
  }

  /// The money, walking the rope from whoever owed it.
  void _coin(Canvas canvas, List<Path> ropes, RopePayment payment) {
    final t = clock.value / .5;
    if (t <= 0 || t >= 1 || payment.from == payment.to) return;
    final gone = Motion.cross.transform(t);
    final at = lerp(payment.from.toDouble(), payment.to.toDouble(), gone);
    final i = at.floor().clamp(0, ropes.length - 1);
    final PathMetric rope = ropes[i].computeMetrics().first;
    final place = rope.getTangentForOffset(rope.length * clamp01(at - i))!.position;
    // Grows out of one hand and into the other.
    final r = 13 * smoothstep(0, .14, t) * (1 - smoothstep(.88, 1, t));
    final centre = place.translate(0, -r * .9);
    canvas
      ..drawCircle(centre, r, Paint()..color = const Color(0xFFFFC426))
      ..drawCircle(
        centre,
        r,
        Paint()
          ..color = const Color(0xFF1C1500)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    if (r < 4) return;
    final sign = TextPainter(
      text: TextSpan(
        text: '₹',
        style: Type.figure(r * 1.35, weight: 720).copyWith(color: const Color(0xFF1C1500)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    sign
      ..paint(canvas, centre - Offset(sign.width / 2, sign.height / 2))
      ..dispose();
  }

  @override
  bool shouldRepaint(_RopePainter old) =>
      old.from != from || old.to != to || old.paying != paying || old.light != light || old.c != c;
}
