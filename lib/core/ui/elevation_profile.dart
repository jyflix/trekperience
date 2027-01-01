import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/ascend.dart';
import '../motion/motion.dart';
import '../scenery/landmarks.dart';
import '../scenery/light.dart';
import '../scenery/noise.dart' show clamp01, lerp;
import '../theme/palette.dart';
import '../theme/type.dart';
import '../util/format.dart';

/// A point on a route.
typedef ProfilePoint = ({double km, double altitudeM, String? name});

/// The climb, drawn as the hill it is.
///
/// It sketches itself when it first appears, then a walker stands at
/// [progress]. Drag along it to read any point. Pass [onScrub] to follow the
/// finger, for example to highlight a day.
class ElevationProfile extends StatefulWidget {
  const ElevationProfile({
    required this.points,
    this.height = 190,
    this.progress,
    this.onScrub,
    this.feet = false,
    this.showNames = true,
    this.scrubbable = true,
    this.compact = false,
    this.compareWith,
    super.key,
  });

  final List<ProfilePoint> points;
  final double height;

  /// Distance walked as a share of the route, 0-1. Animate it freely; only the
  /// painter repaints.
  final ValueListenable<double>? progress;
  final ValueChanged<double?>? onScrub;
  final bool feet;
  final bool showNames;
  final bool scrubbable;

  /// Hides the axis and labels, for cards.
  final bool compact;

  /// A second route drawn as an outline behind, for comparing.
  final List<ProfilePoint>? compareWith;

  @override
  State<ElevationProfile> createState() => _ElevationProfileState();
}

class _ElevationProfileState extends State<ElevationProfile> {
  double? _scrub;
  final _still = ValueNotifier<double>(0);

  void _at(double x, double width) {
    final t = clamp01((x - _ProfilePainter.padX) / (width - _ProfilePainter.padX * 2));
    if (_scrub == null || (t - _scrub!).abs() > .004) {
      if (_scrub == null || (t * 24).floor() != (_scrub! * 24).floor()) Haptics.tick();
      setState(() => _scrub = t);
      widget.onScrub?.call(t);
    }
  }

  void _leave() {
    setState(() => _scrub = null);
    widget.onScrub?.call(null);
  }

  @override
  void dispose() {
    _still.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    final high = pts.map((p) => p.altitudeM).reduce(math.max);
    final low = pts.map((p) => p.altitudeM).reduce(math.min);
    return Semantics(
      label:
          'Elevation profile, ${pts.last.km.toStringAsFixed(1)} kilometres, '
          'from ${Format.altitude(low, feet: widget.feet)} to ${Format.altitude(high, feet: widget.feet)}',
      excludeSemantics: true,
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, box) {
            final painted = Reveal(
              duration: const Duration(milliseconds: 1500),
              builder: (context, t) => RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _ProfilePainter(
                    points: pts,
                    other: widget.compareWith,
                    t: t,
                    progress: widget.progress ?? _still,
                    hasWalker: widget.progress != null,
                    scrub: _scrub,
                    c: context.palette,
                    feet: widget.feet,
                    names: widget.showNames && !widget.compact,
                    axis: !widget.compact,
                    scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  ),
                ),
              ),
            );
            if (!widget.scrubbable) return painted;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => _at(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => _at(d.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => _leave(),
              onHorizontalDragCancel: _leave,
              onTapDown: (d) => _at(d.localPosition.dx, box.maxWidth),
              onTapUp: (_) => _leave(),
              child: painted,
            );
          },
        ),
      ),
    );
  }
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.points,
    required this.other,
    required this.t,
    required this.progress,
    required this.hasWalker,
    required this.scrub,
    required this.c,
    required this.feet,
    required this.names,
    required this.axis,
    required this.scaler,
  }) : super(repaint: progress);

  static const padX = 6.0;

  final List<ProfilePoint> points;
  final List<ProfilePoint>? other;
  final double t;
  final ValueListenable<double> progress;
  final bool hasWalker;
  final double? scrub;
  final Palette c;
  final bool feet;
  final bool names;
  final bool axis;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = axis ? 20.0 : 2.0;
    final head = names ? 46.0 : (hasWalker ? 30.0 : 10.0);
    final all = [...points, ...?other];
    final km = all.map((p) => p.km).reduce(math.max);
    final hi = all.map((p) => p.altitudeM).reduce(math.max);
    final lo = all.map((p) => p.altitudeM).reduce(math.min);
    // Flat walks should look flat: never stretch less than 300 m to full height.
    final span = math.max(300.0, hi - lo) * 1.02;
    final plot = size.height - foot - head;
    final wide = size.width - padX * 2;

    Offset spot(double k, double alt) =>
        Offset(padX + k / km * wide, head + plot * (1 - (alt - lo) / span * .94 - .02));

    final line = _smooth([for (final p in points) spot(p.km, p.altitudeM)]);
    final metrics = line.computeMetrics().first;

    if (other case final o?) {
      final ghost = _smooth([for (final p in o) spot(p.km, p.altitudeM)]);
      canvas.drawPath(
        ghost,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.inkFaint,
      );
    }

    final drawn = metrics.extractPath(0, metrics.length * t);
    final end = metrics.getTangentForOffset(metrics.length * t)!.position;
    final base = size.height - foot;
    final area = Path.from(drawn)
      ..lineTo(end.dx, base)
      ..lineTo(padX, base)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c.ink.withValues(alpha: c.night ? .26 : .15),
            c.ink.withValues(alpha: .03),
          ],
        ).createShader(Rect.fromLTRB(0, head, size.width, base)),
    );

    final routeKm = points.last.km;
    final walked = hasWalker ? clamp01(progress.value) * t : 0.0;
    final walkedAt = _alongX(metrics, padX + walked * routeKm / km * wide);
    if (walked > 0) {
      final done = Path.from(metrics.extractPath(0, walkedAt))
        ..lineTo(padX + walked * routeKm / km * wide, base)
        ..lineTo(padX, base)
        ..close();
      canvas.drawPath(done, Paint()..color = c.sun.withValues(alpha: c.night ? .30 : .42));
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(drawn, pen..color = c.ink);

    if (axis) {
      canvas.drawLine(
        Offset(0, base + .5),
        Offset(size.width, base + .5),
        Paint()
          ..color = c.line
          ..strokeWidth = 1,
      );
      final from = names ? points.first.name : null, to = names ? points.last.name : null;
      final half = size.width * .48;
      _label(
        canvas,
        from ?? '0',
        Offset(padX, base + 5),
        c.inkSoft,
        size.width,
        anchor: 0,
        maxWidth: half,
      );
      _label(
        canvas,
        '${to == null ? '' : '$to, '}${_trim(routeKm)} km',
        Offset(padX + routeKm / km * wide, base + 5),
        c.inkSoft,
        size.width,
        anchor: 1,
        maxWidth: half,
      );
    }

    // Named stops appear as the line passes them. A name sits on the open side
    // of its slope, and stays away if it would run into another.
    if (names && scrub == null) {
      final top = points.fold(points.first, (a, b) => b.altitudeM > a.altitudeM ? b : a);
      final taken = <Rect>[];
      void name(String text, Offset at, double anchor) {
        final w = math.min(108.0, _measure(text));
        final box = Rect.fromLTWH(at.dx - w * anchor, at.dy, w, 16);
        if (box.left < 0 ||
            box.right > size.width ||
            taken.any((r) => r.inflate(5).overlaps(box))) {
          return;
        }
        taken.add(box);
        _label(canvas, text, at, c.inkSoft, size.width, anchor: anchor, maxWidth: 108);
      }

      final peak = spot(top.km, top.altitudeM);
      if (peak.dx <= end.dx + 1) {
        final text = Format.altitude(top.altitudeM, feet: feet);
        final w = _measure(text, strong: true);
        final left = (peak.dx - w / 2).clamp(0.0, size.width - w);
        taken.add(Rect.fromLTWH(left, peak.dy - 42, w, 40));
        _flag(canvas, peak);
        _label(canvas, text, Offset(peak.dx, peak.dy - 42), c.ink, size.width, strong: true);
      }
      for (final (i, p) in points.indexed) {
        final s = spot(p.km, p.altitudeM);
        if (s.dx > end.dx + 1 || p.name == null) continue;
        canvas
          ..drawCircle(s, 4.5, Paint()..color = c.surface)
          ..drawCircle(s, 3, Paint()..color = c.ink);
        if (i == 0 || i == points.length - 1 || identical(p, top) || p == top) continue;
        final rises = p.altitudeM >= points[i - 1].altitudeM,
            falls = points[i + 1].altitudeM <= p.altitudeM;
        if (rises && falls) {
          name(p.name!, s.translate(0, -23), .5);
        } else if (rises) {
          name(p.name!, s.translate(-7, -19), 1);
        } else if (falls) {
          name(p.name!, s.translate(7, -19), 0);
        } else {
          name(p.name!, s.translate(0, 8), .5);
        }
      }
    }

    if (hasWalker && scrub == null && t > .98) {
      final at = metrics.getTangentForOffset(walkedAt);
      if (at != null) {
        final light = Light.at(c.night ? 20.5 : 9);
        Landmarks.trekker(canvas, light, at.position, 27, progress.value * 260);
      }
    }

    if (scrub case final s?) {
      final x = padX + s * routeKm / km * wide;
      final at = metrics.getTangentForOffset(_alongX(metrics, x))!.position;
      final k = s * routeKm;
      canvas.drawLine(
        Offset(at.dx, head - 6),
        Offset(at.dx, base),
        Paint()
          ..color = c.inkSoft
          ..strokeWidth = 1,
      );
      canvas
        ..drawCircle(at, 8, Paint()..color = c.surface)
        ..drawCircle(at, 6, Paint()..color = c.sun)
        ..drawCircle(at, 6, pen..color = c.ink);
      final near = points.fold(
        points.first,
        (a, b) => (a.km - k).abs() <= (b.km - k).abs() ? a : b,
      );
      final alt = _altitudeAt(k);
      final close = (near.km - k).abs() < routeKm * .03 && near.name != null;
      final text =
          '${close ? '${near.name}  ' : ''}${Format.altitude(alt, feet: feet)}  ${_trim(k)} km';
      _pill(canvas, text, Offset(at.dx, 2), size.width);
    }
  }

  double _altitudeAt(double k) {
    for (var i = 1; i < points.length; i++) {
      if (points[i].km >= k) {
        final a = points[i - 1], b = points[i];
        final u = b.km == a.km ? 0.0 : (k - a.km) / (b.km - a.km);
        return lerp(a.altitudeM, b.altitudeM, u);
      }
    }
    return points.last.altitudeM;
  }

  /// Length along the path at which it crosses [x]. The profile never doubles
  /// back, so a bisection is enough.
  double _alongX(PathMetric metrics, double x) {
    var a = 0.0, b = metrics.length;
    for (var i = 0; i < 18; i++) {
      final m = (a + b) / 2;
      metrics.getTangentForOffset(m)!.position.dx < x ? a = m : b = m;
    }
    return (a + b) / 2;
  }

  /// Monotone in x, and never overshoots a summit that isn't there.
  static Path _smooth(List<Offset> p) {
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    if (p.length < 3) {
      for (final o in p.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      return path;
    }
    final slope = [
      for (var i = 0; i < p.length - 1; i++) (p[i + 1].dy - p[i].dy) / (p[i + 1].dx - p[i].dx),
    ];
    final m = <double>[slope.first];
    for (var i = 1; i < p.length - 1; i++) {
      m.add(slope[i - 1] * slope[i] <= 0 ? 0 : 2 / (1 / slope[i - 1] + 1 / slope[i]));
    }
    m.add(slope.last);
    for (var i = 0; i < p.length - 1; i++) {
      final dx = (p[i + 1].dx - p[i].dx) / 3;
      path.cubicTo(
        p[i].dx + dx,
        p[i].dy + m[i] * dx,
        p[i + 1].dx - dx,
        p[i + 1].dy - m[i + 1] * dx,
        p[i + 1].dx,
        p[i + 1].dy,
      );
    }
    return path;
  }

  void _flag(Canvas canvas, Offset s) {
    canvas.drawLine(
      s,
      s.translate(0, -20),
      Paint()
        ..color = c.ink
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(s.dx, s.dy - 21)
        ..lineTo(s.dx + 13, s.dy - 16.5)
        ..lineTo(s.dx, s.dy - 12)
        ..close(),
      Paint()..color = c.sun,
    );
  }

  double _measure(String s, {bool strong = false}) {
    final p = TextPainter(
      text: TextSpan(text: s, style: strong ? Type.smallStrong : Type.caption),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  void _label(
    Canvas canvas,
    String s,
    Offset at,
    Color color,
    double limit, {
    double anchor = .5,
    bool strong = false,
    double maxWidth = double.infinity,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: (strong ? Type.smallStrong : Type.caption).copyWith(color: color),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    final w = p.width;
    p
      ..paint(
        canvas,
        Offset((at.dx - w * anchor).clamp(0.0, math.max<double>(0, limit - w)), at.dy),
      )
      ..dispose();
  }

  void _pill(Canvas canvas, String s, Offset topCenter, double limit) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: Type.smallStrong.copyWith(color: c.surface),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final w = p.width + 20, h = p.height + 10;
    final x = (topCenter.dx - w / 2).clamp(0.0, math.max<double>(0, limit - w));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, topCenter.dy, w, h), const Radius.circular(9)),
      Paint()..color = c.ink,
    );
    p
      ..paint(canvas, Offset(x + 10, topCenter.dy + 5))
      ..dispose();
  }

  static String _trim(double v) =>
      v >= 100 || v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  @override
  bool shouldRepaint(_ProfilePainter old) =>
      old.t != t ||
      old.scrub != scrub ||
      old.c != c ||
      old.feet != feet ||
      old.points != points ||
      old.other != other;
}
