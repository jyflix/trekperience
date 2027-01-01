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

  /// The stop that a screen reader was last told about. It has no finger to
  /// run along the line, so it goes up and down from stop to stop.
  int? _stop;

  /// The places with a name, or a dozen points where nothing has one.
  List<ProfilePoint> get _stops {
    final all = widget.points;
    final named = [
      for (final point in all)
        if (point.name != null) point,
    ];
    if (named.length > 1) return named;
    final step = math.max(1, (all.length - 1) / 12);
    return [for (var i = 0.0; i < all.length - 1; i += step) all[i.round()], all.last];
  }

  String _say(ProfilePoint stop) => [
    ?stop.name,
    Format.altitude(stop.altitudeM, feet: widget.feet),
    Format.km(stop.km),
  ].join(', ');

  void _goTo(int stop, List<ProfilePoint> stops) {
    final share = stops[stop].km / math.max(.001, widget.points.last.km);
    setState(() {
      _stop = stop;
      _scrub = clamp01(share);
    });
    widget.onScrub?.call(_scrub);
  }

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
    final stops = widget.scrubbable ? _stops : const <ProfilePoint>[];
    final at = stops.isEmpty ? null : math.min(_stop ?? 0, stops.length - 1);
    final next = at == null || at == stops.length - 1 ? null : at + 1;
    final last = at == null || at == 0 ? null : at - 1;
    return Semantics(
      label:
          'Elevation profile, ${pts.last.km.toStringAsFixed(1)} kilometres, '
          'from ${Format.altitude(low, feet: widget.feet)} to ${Format.altitude(high, feet: widget.feet)}',
      value: at == null ? null : _say(stops[at]),
      increasedValue: next == null ? null : _say(stops[next]),
      decreasedValue: last == null ? null : _say(stops[last]),
      onIncrease: next == null ? null : () => _goTo(next, stops),
      onDecrease: last == null ? null : () => _goTo(last, stops),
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

    final walker = hasWalker && t > .98 ? metrics.getTangentForOffset(walkedAt)?.position : null;

    // Named stops appear as the line passes them. A name sits on the open side
    // of its slope, whole or not at all, and stays away if it would run into
    // the line, the walker or another name.
    if (names && scrub == null) {
      final top = points.fold(points.first, (a, b) => b.altitudeM > a.altitudeM ? b : a);
      final taken = <Rect>[
        if (walker != null) Rect.fromLTWH(walker.dx - 9, walker.dy - 27, 18, 27),
      ];
      bool meetsLine(Rect box) {
        for (var x = box.left; x <= box.right; x += 5) {
          final y = spot(0, _altitudeAt(clamp01((x - padX) / wide) * km)).dy;
          if (y > box.top - 1 && y < box.bottom + 1) return true;
        }
        return false;
      }

      // [at] is the side of the words that is next to the stop.
      void name(String words, Offset at, Alignment side) {
        final text = _words(words, Type.caption.copyWith(color: c.inkSoft));
        final box =
            at - Offset(text.width * (side.x + 1) / 2, text.height * (side.y + 1) / 2) & text.size;
        final fits =
            text.width <= size.width * .5 &&
            box.left >= 0 &&
            box.right <= size.width &&
            box.bottom <= base &&
            !taken.any((r) => r.inflate(4).overlaps(box)) &&
            !meetsLine(box);
        if (fits) {
          taken.add(box);
          text.paint(canvas, box.topLeft);
        }
        text.dispose();
      }

      final peak = spot(top.km, top.altitudeM);
      if (peak.dx <= end.dx + 1) {
        final text = _words(
          Format.altitude(top.altitudeM, feet: feet),
          Type.smallStrong.copyWith(color: c.ink),
        );
        final left = (peak.dx - text.width / 2).clamp(0.0, size.width - text.width);
        final at = Offset(left, math.max(0, peak.dy - 23 - text.height));
        taken.add(at & Size(text.width, peak.dy - at.dy));
        _flag(canvas, peak);
        text
          ..paint(canvas, at)
          ..dispose();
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
          name(p.name!, s.translate(0, -7), Alignment.bottomCenter);
        } else if (rises) {
          name(p.name!, s.translate(-7, -3), Alignment.bottomRight);
        } else if (falls) {
          name(p.name!, s.translate(7, -3), Alignment.bottomLeft);
        } else {
          name(p.name!, s.translate(0, 8), Alignment.topCenter);
        }
      }
    }

    if (walker != null && scrub == null) {
      Landmarks.trekker(canvas, Light.at(c.night ? 20.5 : 9), walker, 27, progress.value * 260);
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

  TextPainter _words(String words, TextStyle style) => TextPainter(
    text: TextSpan(text: words, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();

  void _label(
    Canvas canvas,
    String s,
    Offset at,
    Color color,
    double limit, {
    double anchor = .5,
    double maxWidth = double.infinity,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: Type.caption.copyWith(color: color),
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
