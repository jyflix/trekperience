import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../domain/domain.dart';

/// A red flare over the place somebody is calling from. It goes up when the SOS
/// does and hangs there for as long as the call is open. Once somebody has seen
/// it, a lamp answers from the far side with three flashes, the way the
/// mountains answer.
class FlareSky extends StatefulWidget {
  const FlareSky({required this.status, required this.child, this.launch = true, super.key});

  final IncidentStatus status;

  /// The scene under the flare.
  final Widget child;

  /// False for a call that was already out when the page opened.
  final bool launch;

  @override
  State<FlareSky> createState() => _FlareSkyState();
}

class _FlareSkyState extends State<FlareSky> with TickerProviderStateMixin {
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _hang = AnimationController(vsync: this, duration: const Duration(seconds: 8));
  late final _burn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: _isOut ? 1 : 0,
  );

  bool get _isOut => widget.status != IncidentStatus.resolved;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _rise.value = 1;
      _hang
        ..stop()
        ..value = .1;
    } else {
      if (!widget.launch) _rise.value = 1;
      if (_rise.value < 1 && !_rise.isAnimating) _rise.forward();
      if (!_hang.isAnimating) _hang.repeat();
    }
  }

  @override
  void didUpdateWidget(FlareSky old) {
    super.didUpdateWidget(old);
    _isOut ? _burn.forward() : _burn.reverse();
  }

  @override
  void dispose() {
    _rise.dispose();
    _hang.dispose();
    _burn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _FlarePainter(
      rise: _rise,
      hang: _hang,
      burn: _burn,
      isAnswered:
          widget.status == IncidentStatus.acknowledged ||
          widget.status == IncidentStatus.responding,
    ),
    child: widget.child,
  );
}

class _FlarePainter extends CustomPainter {
  _FlarePainter({
    required this.rise,
    required this.hang,
    required this.burn,
    required this.isAnswered,
  }) : super(repaint: Listenable.merge([rise, hang, burn]));

  final ValueListenable<double> rise, hang, burn;
  final bool isAnswered;

  static const _red = Color(0xFFFF3B30);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    if (burn.value > 0) _flare(canvas, size);
    if (isAnswered) _lamp(canvas, size);
    canvas.restore();
  }

  void _flare(Canvas canvas, Size size) {
    final up = Curves.easeOutQuart.transform(rise.value);
    // It comes down a little on its parachute and swings.
    final swing = math.sin(hang.value * math.pi * 4);
    final from = Offset(size.width * .46, size.height * 1.02);
    final over = Offset(size.width * .55, size.height * .36);
    final top = Offset(size.width * .82, size.height * .50);
    Offset at(double u) => Offset.lerp(Offset.lerp(from, over, u), Offset.lerp(over, top, u), u)!;
    final spot = at(up) + Offset(swing * 3, math.cos(hang.value * math.pi * 2) * 2);
    final bloom = Curves.easeOut.transform(clamp01((rise.value - .35) / .5)) * burn.value;
    final beat = 1 + .07 * math.sin(hang.value * math.pi * 10);

    // Its light on everything below.
    final reach = size.longestSide * .9;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _red.withValues(alpha: .42 * bloom),
            _red.withValues(alpha: .05 * bloom),
          ],
        ).createShader(Rect.fromCircle(center: spot, radius: reach)),
    );

    final smoke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const parts = 18;
    for (var i = 0; i < parts; i++) {
      final u = up * i / parts, v = up * (i + 1) / parts;
      final near = i / parts;
      final drift = Offset(-10 * (1 - near) * rise.value, 0);
      canvas.drawLine(
        at(u) + drift,
        at(v) + drift * ((parts - i - 1) / math.max(1, parts - i)),
        smoke
          ..strokeWidth = lerp(5, 2, near)
          ..color = const Color(0xFFFFE3DC)
              .withValues(alpha: lerp(.04, .5, near) * lerp(1, .55, rise.value) * burn.value),
      );
    }

    final glow = 74.0 * beat * lerp(.35, 1, bloom);
    canvas
      ..drawCircle(
        spot,
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFF7A62).withValues(alpha: .85 * burn.value),
              _red.withValues(alpha: .32 * burn.value),
              _red.withValues(alpha: 0),
            ],
            stops: const [0, .34, 1],
          ).createShader(Rect.fromCircle(center: spot, radius: glow)),
      )
      ..drawCircle(spot, 10 * beat, Paint()..color = _red.withValues(alpha: burn.value))
      ..drawCircle(spot, 5.5, Paint()..color = Colors.white.withValues(alpha: burn.value));
  }

  /// Three flashes, a long rest.
  void _lamp(Canvas canvas, Size size) {
    final t = hang.value * 8;
    var light = 0.0;
    for (final start in const [.6, 1.9, 3.2]) {
      light = math.max(light, clamp01(1 - (t - start).abs() / .5));
    }
    final spot = Offset(size.width * .12, size.height * .66);
    final reach = 12 + 30 * light;
    canvas
      ..drawCircle(
        spot,
        reach,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFE9A8).withValues(alpha: .35 + .6 * light),
              const Color(0x00FFE9A8),
            ],
          ).createShader(Rect.fromCircle(center: spot, radius: reach)),
      )
      ..drawCircle(spot, 2.4 + 1.6 * light, Paint()..color = const Color(0xFFFFF6D8));
  }

  @override
  bool shouldRepaint(_FlarePainter old) => old.isAnswered != isAnswered;
}

/// The red of the button running out over the whole screen once the ring has
/// closed, and clearing again.
class SosBurst extends StatelessWidget {
  const SosBurst({required this.progress, required this.from, super.key});

  final Animation<double> progress;

  /// The middle of the button, on the screen.
  final Offset from;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(size: Size.infinite, painter: _BurstPainter(progress, from)),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.progress, this.from) : super(repaint: progress);

  final Animation<double> progress;
  final Offset from;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final grown = Curves.easeInCubic.transform(clamp01(t / .36));
    final clear = Curves.easeOut.transform(clamp01((t - .42) / .58));
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawCircle(
        from,
        lerp(90, size.longestSide * 1.1, grown),
        Paint()..color = const Color(0xFFC8102E).withValues(alpha: 1 - clear),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.from != from;
}
