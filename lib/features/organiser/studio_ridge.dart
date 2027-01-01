import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The edge where the page meets the scene, shaped by the walk itself. Each
/// number that is typed moves the hill.
class RouteRidge extends StatefulWidget {
  const RouteRidge({
    required this.route,
    required this.open,
    required this.seed,
    required this.labelInk,
    required this.labelGlow,
    this.fromKm,
    this.toKm,
    this.feet = false,
    super.key,
  });

  final List<Waypoint> route;

  /// 0 keeps it as low as on any other page, 1 lets it stand tall and name
  /// its highest point.
  final double open;
  final int seed;

  /// For words that stand in the sky.
  final Color labelInk;
  final List<Shadow> labelGlow;

  /// The stretch that is being worked on.
  final double? fromKm, toKm;
  final bool feet;

  @override
  State<RouteRidge> createState() => _RouteRidgeState();
}

class _RouteRidgeState extends State<RouteRidge> with TickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, duration: Motion.settle, value: 1);
  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: widget.open,
  );
  late List<double> _to = ridgeOf(widget.route, widget.seed);
  late List<double> _from = _to;

  List<double> get _now {
    final t = Motion.ascend.transform(_move.value);
    return [for (var i = 0; i < _to.length; i++) lerp(_from[i], _to[i], t)];
  }

  @override
  void didUpdateWidget(RouteRidge old) {
    super.didUpdateWidget(old);
    final still = Motion.reduced(context);
    final next = ridgeOf(widget.route, widget.seed);
    var same = true;
    for (var i = 0; i < next.length && same; i++) {
      same = (next[i] - _to[i]).abs() < 1e-6;
    }
    if (!same) {
      _from = _now;
      _to = next;
      still ? _move.value = 1 : _move.forward(from: 0);
    }
    if (old.open != widget.open) {
      still ? _rise.value = widget.open : _rise.animateTo(widget.open, curve: Motion.cross);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: Listenable.merge([_move, _rise]),
      builder: (context, _) => CustomPaint(
        size: Size.infinite,
        painter: _RidgePainter(
          heights: _now,
          open: _rise.value,
          route: widget.route,
          fromKm: widget.fromKm,
          toKm: widget.toKm,
          feet: widget.feet,
          labelInk: widget.labelInk,
          labelGlow: widget.labelGlow,
          c: context.palette,
        ),
      ),
    ),
  );
}

const _samples = 97;

/// The route as heights from 0 to 1 at even steps, a little rounded. Without a
/// route it is just some hill.
List<double> ridgeOf(List<Waypoint> route, int seed) {
  if (route.length < 2) {
    final s = seed * .73;
    return [
      for (var i = 0; i < _samples; i++)
        () {
          final u = i / (_samples - 1);
          return .18 +
              math.pow(math.sin(u * 3.0 + s).abs(), 1.4) * .5 +
              math.sin(u * 11 + s * 2).abs() * .2 +
              math.sin(u * 29 + s * 3) * .05;
        }(),
    ];
  }
  final low = route.map((p) => p.altitudeM).reduce(math.min);
  final high = route.map((p) => p.altitudeM).reduce(math.max);
  // A stroll by the sea must not look like a mountain.
  final span = math.max(high - low, 120);
  final length = route.last.km;
  final raw = <double>[];
  var leg = 0;
  for (var i = 0; i < _samples; i++) {
    final km = i / (_samples - 1) * length;
    while (leg < route.length - 2 && km > route[leg + 1].km) {
      leg++;
    }
    final a = route[leg], b = route[leg + 1];
    final t = b.km == a.km ? 1.0 : clamp01((km - a.km) / (b.km - a.km));
    final height = lerp(a.altitudeM.toDouble(), b.altitudeM.toDouble(), t);
    raw.add(.08 + (height - low) / span * .92);
  }
  return [
    for (var i = 0; i < _samples; i++)
      () {
        final from = math.max(0, i - 2), to = math.min(_samples - 1, i + 2);
        var sum = 0.0;
        for (var j = from; j <= to; j++) {
          sum += raw[j];
        }
        return sum / (to - from + 1);
      }(),
  ];
}

class _RidgePainter extends CustomPainter {
  _RidgePainter({
    required this.heights,
    required this.open,
    required this.route,
    required this.fromKm,
    required this.toKm,
    required this.feet,
    required this.labelInk,
    required this.labelGlow,
    required this.c,
  });

  final List<double> heights;
  final double open;
  final List<Waypoint> route;
  final double? fromKm, toKm;
  final bool feet;
  final Color labelInk;
  final List<Shadow> labelGlow;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = lerp(3, 26, open);
    final tall = lerp(23, math.max(60, size.height * .42), open);
    Offset at(int i) =>
        Offset(i / (heights.length - 1) * size.width, size.height - foot - heights[i] * tall);

    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < heights.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final land = Path.from(line)
      ..lineTo(size.width, size.height + 1)
      ..lineTo(0, size.height + 1)
      ..close();
    canvas.drawPath(land, Paint()..color = c.ground);
    if (open < .02 || route.length < 2) return;

    final length = route.last.km;
    double x(double km) => km / length * size.width;
    double y(double km) {
      final i = (km / length * (heights.length - 1)).clamp(0.0, heights.length - 1.0);
      final a = i.floor(), b = math.min(a + 1, heights.length - 1);
      return lerp(at(a).dy, at(b).dy, i - a);
    }

    final path = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.5
      ..color = c.ink.withValues(alpha: open);
    canvas.drawPath(line, path);

    if ((fromKm, toKm) case (final from?, final to?) when to > from) {
      final stretch = Rect.fromLTRB(x(from), 0, x(to), size.height + 1);
      canvas
        ..save()
        ..clipRect(stretch)
        ..drawPath(land, Paint()..color = c.sunWash.withValues(alpha: open))
        ..drawPath(
          line,
          path
            ..strokeWidth = 5
            ..color = c.sun.withValues(alpha: open),
        )
        ..restore();
    }

    var peak = route.first;
    for (final point in route) {
      if (point.altitudeM > peak.altitudeM) peak = point;
      final spot = Offset(x(point.km), y(point.km));
      canvas
        ..drawCircle(spot, 4.5 * open, Paint()..color = c.ink.withValues(alpha: open))
        ..drawCircle(spot, 2.4 * open, Paint()..color = c.ground.withValues(alpha: open));
    }

    final top = Offset(x(peak.km), y(peak.km));
    final words = [
      if (peak.name.isNotEmpty) peak.name,
      Format.altitude(peak.altitudeM, feet: feet),
    ].join(', ');
    _text(
      canvas,
      words,
      Offset(top.dx, top.dy - 27),
      Type.smallStrong.copyWith(
        color: labelInk.withValues(alpha: open),
        shadows: open > .9 ? labelGlow : null,
      ),
      size.width,
    );
    final soft = Type.caption.copyWith(color: c.inkSoft.withValues(alpha: open));
    _text(canvas, route.first.name, Offset(8, size.height - 18), soft, size.width, anchor: 0);
    _text(
      canvas,
      Format.km(length),
      Offset(size.width - 8, size.height - 18),
      soft,
      size.width,
      anchor: 1,
    );
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style,
    double width, {
    double anchor = .5,
  }) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: width * .7);
    p
      ..paint(
        canvas,
        Offset((at.dx - p.width * anchor).clamp(12, math.max(12, width - p.width - 12)), at.dy),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_RidgePainter old) => true;
}
