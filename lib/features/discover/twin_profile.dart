import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The climb of a whole walk in [steps] even steps, as (km, metres). Where the
/// route is only drawn to its turning point, the way back is the way up again.
List<Offset> walkOf(Trek trek, {int steps = 90}) {
  final back = trek.routeKm > 0 && trek.distanceKm > trek.routeKm * 1.8;
  final whole = trek.routeKm * (back ? 2 : 1);
  return [
    for (var i = 0; i <= steps; i++)
      () {
        final km = whole * i / steps;
        return Offset(km, trek.altitudeAt(km > trek.routeKm ? whole - km : km));
      }(),
  ];
}

/// Two climbs on one scale: the same kilometres along the ground and the same
/// metres up. Nothing else shows as plainly what a trek asks.
class TwinProfile extends StatefulWidget {
  const TwinProfile({required this.a, required this.b, this.feet = false, super.key});

  final Trek a, b;
  final bool feet;

  @override
  State<TwinProfile> createState() => _TwinProfileState();
}

class _TwinProfileState extends State<TwinProfile> with SingleTickerProviderStateMixin {
  late final _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late _Hills _from = _to;
  late _Hills _to = _Hills.of(widget.a, widget.b);

  @override
  void didUpdateWidget(TwinProfile old) {
    super.didUpdateWidget(old);
    if (old.a.id == widget.a.id && old.b.id == widget.b.id) return;
    _from = _now;
    _to = _Hills.of(widget.a, widget.b);
    Motion.reduced(context) ? _change.value = 1 : _change.forward(from: 0);
  }

  _Hills get _now => _Hills.lerp(_from, _to, Motion.cross.transform(_change.value));

  @override
  void dispose() {
    _change.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final [toneA, toneB, ...] = ChartTones.of(context);
    String height(Trek trek) => Format.altitude(trek.high.altitudeM, feet: widget.feet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label:
              'Both climbs on one scale. ${widget.a.name}, '
              '${Format.km(widget.a.distanceKm)}, up to ${height(widget.a)}. '
              '${widget.b.name}, ${Format.km(widget.b.distanceKm)}, up to ${height(widget.b)}.',
          child: SizedBox(
            height: 190,
            width: double.infinity,
            child: Reveal(
              duration: const Duration(milliseconds: 1500),
              builder: (context, t) => AnimatedBuilder(
                animation: _change,
                builder: (context, _) => CustomPaint(
                  painter: _TwinPainter(
                    hills: _now,
                    t: t,
                    // A height belongs to one hill; it waits until the hill is there.
                    named: ((_change.value - .7) / .3).clamp(0, 1),
                    tones: (toneA, toneB),
                    c: c,
                    tops: (height(widget.a), height(widget.b)),
                    scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: Wrap(
            spacing: 22,
            runSpacing: 6,
            children: [
              _Key(widget.a, tone: toneA, dashed: false),
              _Key(widget.b, tone: toneB, dashed: true),
            ],
          ),
        ),
      ],
    );
  }
}

/// Two walks and the box they share, ready to be drawn or blended.
class _Hills {
  const _Hills(this.a, this.b, {required this.km, required this.low, required this.high});

  factory _Hills.of(Trek a, Trek b) {
    final walks = (walkOf(a), walkOf(b));
    final heights = [...walks.$1, ...walks.$2].map((p) => p.dy);
    final low = heights.reduce(math.min), high = heights.reduce(math.max);
    return _Hills(
      walks.$1,
      walks.$2,
      km: math.max(.1, math.max(walks.$1.last.dx, walks.$2.last.dx)),
      low: low,
      // A walk on the flat should look flat.
      high: math.max(high, low + 300),
    );
  }

  static _Hills lerp(_Hills from, _Hills to, double t) {
    if (t == 1) return to;
    List<Offset> blend(List<Offset> x, List<Offset> y) => [
      for (var i = 0; i < x.length; i++) Offset.lerp(x[i], y[i], t)!,
    ];
    double mid(double x, double y) => x + (y - x) * t;
    return _Hills(
      blend(from.a, to.a),
      blend(from.b, to.b),
      km: mid(from.km, to.km),
      low: mid(from.low, to.low),
      high: mid(from.high, to.high),
    );
  }

  final List<Offset> a, b;
  final double km, low, high;
}

class _TwinPainter extends CustomPainter {
  _TwinPainter({
    required this.hills,
    required this.t,
    required this.named,
    required this.tones,
    required this.c,
    required this.tops,
    required this.scaler,
  });

  final _Hills hills;
  final double t, named;
  final (Color, Color) tones;
  final Palette c;
  final (String, String) tops;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 4.0, head = 34.0;
    final foot = scaler.scale(12) * 1.2 + 8;
    final ground = size.height - foot;
    Offset spot(Offset p) => Offset(
      edge + p.dx / hills.km * (size.width - edge * 2),
      ground - 6 - (p.dy - hills.low) / (hills.high - hills.low) * (ground - head - 6),
    );
    final a = [for (final p in hills.a) spot(p)], b = [for (final p in hills.b) spot(p)];

    // The first stands in front, as it does in the words above.
    _hill(canvas, b, ground, tones.$2, dashed: true);
    _hill(canvas, a, ground, tones.$1, dashed: false);
    canvas.drawLine(
      Offset(0, ground + .5),
      Offset(size.width, ground + .5),
      Paint()..color = c.line,
    );

    final topA = _top(a), topB = _top(b);
    final shown = ((t - .6) / .4).clamp(0.0, 1.0) * named;
    if (shown > 0) {
      final labels = (_text(tops.$1, tones.$1, shown), _text(tops.$2, tones.$2, shown));
      // Side by side at the top, the left one reads leftwards and the right
      // one rightwards, so that they never lie on each other.
      final near = (topA.dx - topB.dx).abs() < (labels.$1.width + labels.$2.width) / 2 + 8;
      double x(Offset top, Offset other, TextPainter label, {required bool first}) {
        final left = top.dx < other.dx || (top.dx == other.dx && first);
        final at = near ? (left ? top.dx - label.width - 2 : top.dx + 2) : top.dx - label.width / 2;
        return at.clamp(0.0, size.width - label.width);
      }

      for (final (top, other, label, tone, first) in [
        (topB, topA, labels.$2, tones.$2, false),
        (topA, topB, labels.$1, tones.$1, true),
      ]) {
        canvas
          ..drawCircle(top, 5, Paint()..color = c.ground.withValues(alpha: shown))
          ..drawCircle(top, 3.5, Paint()..color = tone.withValues(alpha: shown));
        final at = Offset(x(top, other, label, first: first), top.dy - label.height - 8);
        // The other hill's line may run through here. It stops short of the
        // number, as a road does on a map.
        _text(label.plainText, c.ground, shown, halo: true)
          ..paint(canvas, at)
          ..dispose();
        label
          ..paint(canvas, at)
          ..dispose();
      }
    }

    final start = _text('0', c.inkSoft, 1, strong: false);
    final end = _text(Format.km(hills.km.round()), c.inkSoft, 1, strong: false);
    start
      ..paint(canvas, Offset(edge, ground + 6))
      ..dispose();
    end
      ..paint(canvas, Offset(size.width - end.width, ground + 6))
      ..dispose();
  }

  void _hill(Canvas canvas, List<Offset> spots, double ground, Color tone, {required bool dashed}) {
    final whole = Path()..addPolygon(spots, false);
    final metric = whole.computeMetrics().first;
    final length = metric.length * t;
    if (length <= 0) return;
    final walked = metric.extractPath(0, length);
    final end = metric.getTangentForOffset(length)!.position;
    canvas.drawPath(
      Path.from(walked)
        ..lineTo(end.dx, ground)
        ..lineTo(spots.first.dx, ground)
        ..close(),
      Paint()..color = tone.withValues(alpha: c.night ? .20 : .13),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = tone;
    if (!dashed) {
      canvas.drawPath(walked, pen);
      return;
    }
    for (var at = 0.0; at < length; at += 9) {
      canvas.drawPath(metric.extractPath(at, math.min(at + 4.5, length)), pen);
    }
  }

  static Offset _top(List<Offset> spots) =>
      spots.reduce((best, spot) => spot.dy < best.dy ? spot : best);

  /// The [halo] is the same text written with a broad pen.
  TextPainter _text(
    String text,
    Color color,
    double alpha, {
    bool strong = true,
    bool halo = false,
  }) {
    final style = strong ? Type.smallStrong : Type.caption;
    final ink = color.withValues(alpha: alpha);
    return TextPainter(
      text: TextSpan(
        text: text,
        style: halo
            ? style.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 7
                  ..strokeJoin = StrokeJoin.round
                  ..color = ink,
              )
            : style.copyWith(color: ink),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
  }

  @override
  bool shouldRepaint(_TwinPainter old) =>
      old.hills != hills ||
      old.t != t ||
      old.named != named ||
      old.c != c ||
      old.tops != tops ||
      old.scaler != scaler ||
      old.tones != tones;
}

/// Which line is which.
class _Key extends StatelessWidget {
  const _Key(this.trek, {required this.tone, required this.dashed});

  final Trek trek;
  final Color tone;
  final bool dashed;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(
        size: const Size(23, 3),
        painter: _DashPainter(tone, dashed: dashed),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text.rich(
          TextSpan(
            text: trek.name,
            style: Type.smallStrong.ink(context),
            children: [
              TextSpan(
                // Number and unit stay on one line.
                text: '  ${Format.km(trek.distanceKm).replaceAll(' ', '\u00A0')}',
                style: Type.small.soft(context),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.tone, {required this.dashed});

  final Color tone;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = tone;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
      return;
    }
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4.5, size.width), y), pen);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.tone != tone || old.dashed != dashed;
}
