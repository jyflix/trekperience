import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSliverRefreshControl, RefreshIndicatorMode;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../phone/screen_turn.dart';
import '../scenery/light.dart';
import '../scenery/noise.dart' show clamp01, lerp;
import '../theme/palette.dart';
import 'motion.dart';

/// Parallax from tilting the phone, -1 to 1 on each axis, smoothed.
///
/// Silent on devices without a sensor, in tests, and when motion is reduced.
class TiltBuilder extends StatefulWidget {
  const TiltBuilder({required this.builder, this.strength = 1, super.key});

  final Widget Function(BuildContext context, ValueListenable<Offset> tilt) builder;
  final double strength;

  @override
  State<TiltBuilder> createState() => _TiltBuilderState();
}

class _TiltBuilderState extends State<TiltBuilder> {
  final _tilt = ValueNotifier(Offset.zero);
  final _turn = ScreenTurn();
  StreamSubscription<AccelerometerEvent>? _sub;
  Offset? _rest;
  int _quarters = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = !Motion.reduced(context) && TickerMode.valuesOf(context).enabled;
    if (on && _sub == null) {
      // Phones stay upright, so only a tablet has to be asked how it lies.
      if (MediaQuery.sizeOf(context).shortestSide >= 600) _turn.start();
      _listen();
    } else if (!on) {
      _turn.stop();
      _sub?.cancel();
      _sub = null;
    }
  }

  void _listen() {
    try {
      _sub = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen(
        (e) {
          if (_quarters != _turn.quarters) {
            _quarters = _turn.quarters;
            _rest = null;
          }
          final along = _turn(e.x, e.y, e.z);
          final now = Offset(along.x, along.y);
          // However the phone is being held counts as level, and "level" drifts
          // slowly towards it.
          _rest = _rest == null ? now : Offset.lerp(_rest, now, .012);
          final d = (now - _rest!) / 4.5 * widget.strength;
          final target = Offset(d.dx.clamp(-1.0, 1.0), (-d.dy).clamp(-1.0, 1.0));
          final next = Offset.lerp(_tilt.value, target, .12)!;
          if ((next - _tilt.value).distance > .0015) _tilt.value = next;
        },
        onError: (_) => _sub?.cancel(),
        cancelOnError: true,
      );
    } on Object {
      _sub = null;
    }
  }

  @override
  void dispose() {
    _turn.stop();
    _sub?.cancel();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _tilt);
}

/// Pull down and the sun comes up from behind the hills.
///
/// It only notices the pull as the first sliver of a `CustomScrollView`, or
/// directly after a pinned one. The view also has to be able to overscroll; use
/// [physics] for that.
class SunRefresh extends StatelessWidget {
  const SunRefresh({required this.onRefresh, this.inset = 0, super.key});

  final Future<void> Function() onRefresh;

  /// Empty space at the top of whatever follows, such as the status bar's. The
  /// sun rises inside it instead of behind the clock.
  final double inset;

  static const physics = BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget build(BuildContext context) => _AsFarAsItFits(
    child: CupertinoSliverRefreshControl(
      refreshTriggerPullDistance: 120,
      refreshIndicatorExtent: 84,
      onRefresh: () async {
        Haptics.land();
        await onRefresh();
      },
      builder: (context, mode, pulled, trigger, _) => _SunriseStrip(
        t: mode == RefreshIndicatorMode.drag ? clamp01(pulled / trigger) : clamp01(pulled / 84),
        spinning: mode == RefreshIndicatorMode.refresh || mode == RefreshIndicatorMode.armed,
        inset: inset,
      ),
    ),
  );
}

/// On a small phone with large letters the picture above the sun can leave it less
/// room than it takes. Then it only counts as far as it is on the screen, which is
/// the rule for everything in a list.
class _AsFarAsItFits extends SingleChildRenderObjectWidget {
  const _AsFarAsItFits({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAsFarAsItFits();
}

class _RenderAsFarAsItFits extends RenderProxySliver {
  @override
  void performLayout() {
    final room = constraints.remainingPaintExtent;
    child!.layout(constraints.copyWith(remainingPaintExtent: room + 1000), parentUsesSize: true);
    final whole = child!.geometry!;
    // A hair less than there is, because fractions do not add up exactly.
    final seen = math.min(whole.paintExtent, math.max(0.0, room - whole.paintOrigin - .01));
    geometry = seen == whole.paintExtent
        ? whole
        : SliverGeometry(
            scrollExtent: whole.scrollExtent,
            paintOrigin: whole.paintOrigin,
            paintExtent: seen,
            layoutExtent: math.min(whole.layoutExtent, seen),
            maxPaintExtent: whole.maxPaintExtent,
            hasVisualOverflow: true,
          );
  }
}

class _SunriseStrip extends StatefulWidget {
  const _SunriseStrip({required this.t, required this.spinning, required this.inset});

  final double t;
  final bool spinning;
  final double inset;

  @override
  State<_SunriseStrip> createState() => _SunriseStripState();
}

class _SunriseStripState extends State<_SunriseStrip> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  void _sync() {
    // Without movement the sun simply stands there while the page refreshes.
    final turns = widget.spinning && !Motion.reduced(context);
    if (turns && !_c.isAnimating) {
      _c.repeat();
    } else if (!turns && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_SunriseStrip old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.spinning ? 'Refreshing' : null,
    child: CustomPaint(
      size: Size.infinite,
      painter: _SunrisePainter(widget.t, widget.inset, _c, context.palette),
    ),
  );
}

class _SunrisePainter extends CustomPainter {
  _SunrisePainter(this.t, this.inset, this.spin, this.c) : super(repaint: spin);

  final double t;
  final double inset;
  final Animation<double> spin;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final light = Light.at(lerp(4.6, 7.2, t));
    final w = size.width, h = size.height;
    canvas
      ..save()
      ..translate(0, inset)
      ..clipRect(Rect.fromLTWH(0, -inset, w, h + inset));
    final mid = Offset(w / 2, h + 14 - t * 54);
    final rays = Paint()
      ..color = c.sun.withValues(alpha: .9 * t)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 14; i++) {
      final a = i / 14 * math.pi * 2 + spin.value * math.pi * 2;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(mid + d * 24, mid + d * (28 + 6 * t), rays);
    }
    canvas.drawCircle(mid, 17, Paint()..color = c.sun);
    for (final (i, tone) in [
      Color.lerp(light.haze, c.ground, .35)!,
      Color.lerp(c.inkSoft, c.ground, .62)!,
    ].indexed) {
      final p = Path()..moveTo(0, h);
      for (var k = 0; k <= 40; k++) {
        final u = k / 40;
        final y =
            math.sin(u * 9 + i * 2.2) * 5 +
            math.sin(u * 23 + i) * 2.4 +
            math.sin(u * math.pi) * (10 - i * 3);
        p.lineTo(u * w, h - 11 + i * 6 - y * (.5 + t * .5));
      }
      canvas.drawPath(
        p
          ..lineTo(w, h)
          ..close(),
        Paint()..color = tone,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SunrisePainter old) => old.t != t || old.c != c || old.inset != inset;
}

/// Waiting, shown as someone walking: bootprints appear one after another and
/// fade behind.
class TrailLoader extends StatefulWidget {
  const TrailLoader({this.label, this.width = 132, super.key});

  final String? label;
  final double width;

  @override
  State<TrailLoader> createState() => _TrailLoaderState();
}

class _TrailLoaderState extends State<TrailLoader> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
    value: .55,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label ?? 'Loading',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: Size(widget.width, 34), painter: _PrintsPainter(_c, context.palette.ink)),
        if (widget.label case final l?) ...[
          const SizedBox(height: 10),
          Text(l, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}

class _PrintsPainter extends CustomPainter {
  _PrintsPainter(this.t, this.color) : super(repaint: t);

  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const steps = 6;
    for (var i = 0; i < steps; i++) {
      final age = (t.value * (steps + 2) - i) / 3.2;
      if (age <= 0 || age >= 1) continue;
      final a = math.sin(age * math.pi);
      final x = size.width * (i + .5) / steps;
      final y = size.height * (i.isEven ? .30 : .70);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(math.pi / 2 + (i.isEven ? -.12 : .12))
        ..scale(.8 + .2 * clamp01(age * 5));
      final ink = Paint()..color = color.withValues(alpha: a * .85);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.2, -9.5, 8.4, 11),
            const Radius.circular(4.2),
          ),
          ink,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-3.2, 3, 6.4, 6), const Radius.circular(3)),
          ink,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PrintsPainter old) => old.color != color;
}
