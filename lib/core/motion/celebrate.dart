import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../scenery/landmarks.dart';
import '../scenery/noise.dart' show lerp, smoothstep;
import 'motion.dart';

/// A string of prayer flags that behaves like cloth.
///
/// The rope is a chain of points under gravity and gusts. It drops in from
/// above, swings, and settles; drag across it and it moves with your finger.
class PrayerFlags extends StatefulWidget {
  const PrayerFlags({
    this.height = 150,
    this.flags = 11,
    this.sag = .34,
    this.colors = Landmarks.flagColors,
    super.key,
  });

  final double height;
  final int flags;
  final double sag;
  final List<Color> colors;

  @override
  State<PrayerFlags> createState() => _PrayerFlagsState();
}

class _PrayerFlagsState extends State<PrayerFlags> with SingleTickerProviderStateMixin {
  final _frame = ValueNotifier<int>(0);
  late final Ticker _ticker;
  List<Offset> _now = [], _before = [];
  double _width = 0;
  double _last = 0;
  double _time = 0;

  /// Time that has passed and is not in the rope yet.
  double _owed = 0;
  Offset? _finger;
  Offset _fingerMove = Offset.zero;

  /// The rope moves in steps of its own. In steps of one frame it would be
  /// stretched further on a phone that draws fewer of them.
  static const _beat = 1 / 90;

  int get _links => widget.flags * 2;

  /// Where the rope is right now, between its last two steps.
  List<Offset> get _rope => [
    for (final (i, to) in _now.indexed) Offset.lerp(_before[i], to, _owed / _beat)!,
  ];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_step);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _hang(double width) {
    _width = width;
    final still = Motion.reduced(context);
    _now = [
      for (var i = 0; i <= _links; i++)
        () {
          final t = i / _links;
          final rest = math.sin(t * math.pi) * widget.height * widget.sag * 1.5 + 4;
          return Offset(t * width, still ? rest : -widget.height * .5 - math.sin(t * 9) * 12);
        }(),
    ];
    _before = [..._now];
  }

  void _step(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    _owed = math.min(_owed + math.max(0, t - _last), .1);
    _last = t;
    if (_now.isEmpty) return;
    for (; _owed >= _beat; _owed -= _beat) {
      _swing(_time += _beat);
    }
    _frame.value++;
  }

  void _swing(double t) {
    final drop = smoothstep(0, .7, t);
    for (var i = 0; i < _now.length; i++) {
      final p = _now[i];
      var v = (p - _before[i]) * .99;
      final u = i / _links;
      final gust = math.sin(t * 1.1 + u * 5) * 26 + math.sin(t * 2.7 + u * 11) * 12;
      v += Offset(gust, 900 + gust * 5) * (_beat * _beat);
      if (_finger case final f?) {
        final d = (p - f).distance;
        if (d < 60) v += _fingerMove * (.25 * (1 - d / 60));
      }
      _before[i] = p;
      _now[i] = p + v;
    }
    _fingerMove = Offset.zero;
    // Keep the links the right length. A few passes is plenty for a rope.
    final link = _width / _links * (1 + widget.sag * .42);
    for (var pass = 0; pass < 14; pass++) {
      _now[0] = Offset(0, lerp(-widget.height, 2, drop));
      _now[_links] = Offset(_width, lerp(-widget.height, 2, drop));
      for (var i = 0; i < _links; i++) {
        final a = _now[i], b = _now[i + 1];
        final d = b - a;
        final len = d.distance;
        if (len < .001) continue;
        final push = d * ((len - link) / len * .5);
        _now[i] = a + push;
        _now[i + 1] = b - push;
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth != _width) _hang(box.maxWidth);
        return Listener(
          onPointerDown: (e) => _finger = e.localPosition,
          onPointerMove: (e) {
            _finger = e.localPosition;
            _fingerMove += e.delta;
          },
          onPointerUp: (_) => _finger = null,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(box.maxWidth, widget.height),
              painter: _FlagsPainter(this, _frame),
            ),
          ),
        );
      },
    ),
  );
}

class _FlagsPainter extends CustomPainter {
  _FlagsPainter(this.s, Listenable frame) : super(repaint: frame);

  final _PrayerFlagsState s;

  /// How many seconds a hem is behind its rope.
  static const _trail = 1 / 12;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = s._rope;
    if (pts.isEmpty) return;
    final rope = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      rope.lineTo(p.dx, p.dy);
    }
    final w = size.width / s.widget.flags * .80;
    final h = w * 1.06;
    final colors = s.widget.colors;
    for (var i = 0; i < s.widget.flags; i++) {
      final a = pts[i * 2], b = pts[i * 2 + 1], c = pts[i * 2 + 2];
      final left = Offset.lerp(a, b, .25)!, right = Offset.lerp(b, c, .75)!;
      // The hem trails behind the rope's own movement.
      final lag = (s._now[i * 2 + 1] - s._before[i * 2 + 1]) * (-_trail / _PrayerFlagsState._beat);
      final wave = math.sin(s._time * 3.1 + i * 1.1) * w * .10;
      final hem = Offset(lag.dx.clamp(-w * .5, w * .5) + wave, h);
      final flag = Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(right.dx, right.dy)
        ..quadraticBezierTo(
          right.dx + hem.dx * .2,
          right.dy + h * .55,
          right.dx + hem.dx,
          right.dy + hem.dy,
        )
        ..quadraticBezierTo(
          (left.dx + right.dx) / 2 + hem.dx,
          (left.dy + right.dy) / 2 + hem.dy + wave * .8,
          left.dx + hem.dx,
          left.dy + hem.dy,
        )
        ..quadraticBezierTo(left.dx + hem.dx * .2, left.dy + h * .55, left.dx, left.dy)
        ..close();
      final base = colors[i % colors.length];
      final bounds = flag.getBounds();
      canvas.drawPath(
        flag,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Color.lerp(base, Colors.white, .12)!,
              base,
              Color.lerp(base, Colors.black, .14 + wave.abs() / w)!,
            ],
          ).createShader(bounds),
      );
      // Woodblock lines: a hint of the printed prayer, not an imitation of one.
      final ink = Paint()
        ..color = Color.lerp(base, Colors.black, .55)!.withValues(alpha: .34)
        ..strokeWidth = math.max(.6, w * .022);
      for (var l = 0; l < 4; l++) {
        final t = .28 + l * .15;
        final p = Offset.lerp(left, left + hem, t)!, q = Offset.lerp(right, right + hem, t)!;
        canvas.drawLine(Offset.lerp(p, q, .2)!, Offset.lerp(p, q, l == 3 ? .55 : .8)!, ink);
      }
    }
    canvas.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF8C7A62),
    );
  }

  @override
  bool shouldRepaint(_FlagsPainter old) => old.s != s;
}

/// Petals on the wind, falling once across the whole area.
class PetalFall extends StatefulWidget {
  const PetalFall({this.colors = buransh, this.count = 54, this.seconds = 6, super.key});

  /// Rhododendron, for the Himalaya.
  static const buransh = [Color(0xFFD92F4E), Color(0xFFF0667B), Color(0xFFB81F3D)];

  /// Marigold, for the Sahyadri and everywhere else.
  static const genda = [Color(0xFFFFA51F), Color(0xFFFFC93A), Color(0xFFF07F1F)];

  final List<Color> colors;
  final int count;
  final double seconds;

  @override
  State<PetalFall> createState() => _PetalFallState();
}

class _PetalFallState extends State<PetalFall> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.seconds * 1000).round()),
  );
  late final _petals = () {
    final r = math.Random(7);
    return [
      for (var i = 0; i < widget.count; i++)
        (
          x: r.nextDouble(),
          delay: r.nextDouble() * .42,
          size: 7 + r.nextDouble() * 9,
          spin: r.nextDouble() * 6.28,
          sway: .6 + r.nextDouble(),
        ),
    ];
  }();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Motion.reduced(context) && !_c.isCompleted) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(size: Size.infinite, painter: _PetalPainter(_c, _petals, widget.colors)),
    ),
  );
}

class _PetalPainter extends CustomPainter {
  _PetalPainter(this.t, this.petals, this.colors) : super(repaint: t);

  final Animation<double> t;
  final List<({double x, double delay, double size, double spin, double sway})> petals;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value == 0 || t.value == 1) return;
    for (final (i, p) in petals.indexed) {
      final life = (t.value - p.delay) / .58;
      if (life <= 0 || life >= 1) continue;
      final y = lerp(-30, size.height + 30, life);
      final x = p.x * size.width + math.sin(life * 7 * p.sway + p.spin) * 34 + life * 46;
      final turn = math.cos(life * 11 * p.sway + p.spin);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.spin + life * 5)
        ..scale(1, .25 + .75 * turn.abs());
      final s = p.size;
      final petal = Path()
        ..moveTo(0, -s)
        ..cubicTo(s * .9, -s * .6, s * .7, s * .6, 0, s)
        ..cubicTo(-s * .7, s * .6, -s * .9, -s * .6, 0, -s);
      final c = colors[i % colors.length];
      canvas
        ..drawPath(
          petal,
          Paint()
            ..color = (turn > 0 ? c : Color.lerp(c, Colors.white, .28)!).withValues(
              alpha: smoothstep(1, .86, life),
            ),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter old) => false;
}
