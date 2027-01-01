import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import '../../core/theme/type.dart';
import '../../domain/sky/sights.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/star_map.dart';
import 'sky_map.dart';
import 'sky_motion.dart';
import 'sky_view.dart';
import 'star_painter.dart';

/// The figures people see in the stars, and the names of a few things.
class FigurePainter extends CustomPainter {
  FigurePainter({
    required this.motion,
    required this.sun,
    required this.scaler,
    required this.names,
    this.clear = EdgeInsets.zero,
  }) : super(repaint: motion);

  final SkyMotion motion;

  /// The lines go behind the hills, the names and the ring go in front.
  final bool names;

  /// Where the controls lie. No name goes there.
  final EdgeInsets clear;

  /// The colour of what is picked.
  final Color sun;
  final TextScaler scaler;

  final _names = <(String, bool), TextPainter>{};

  @override
  void paint(Canvas canvas, Size size) {
    final view = motion.view(size);
    final sky = motion.sky;
    final picked = motion.picked;
    final dark = smoothstep(2.4, 4.4, sky.faintest);
    if (!names) {
      for (final sight in Sights.figures) {
        if (sight.lines.isEmpty || sight == picked) continue;
        _figure(canvas, view, sky, sight, 1, Colors.white.withValues(alpha: .2 * dark), .9);
      }
      if (picked != null) _figure(canvas, view, sky, picked, motion.drawn, sun, 1.9);
      return;
    }
    if (picked != null && picked.lines.isEmpty) _ring(canvas, view, sky, picked);

    final taken = <Rect>[];
    if (picked != null) _name(canvas, view, sky, picked, taken, strong: true);
    for (final sight in Sights.all) {
      if (sight != picked) _name(canvas, view, sky, sight, taken);
    }
  }

  void _figure(
    Canvas canvas,
    SkyView view,
    SkyMoment sky,
    Sight sight,
    double drawn,
    Color colour,
    double width,
  ) {
    final legs = <(Offset, Offset)>[];
    var total = 0.0;
    for (final run in sight.lines) {
      for (var i = 1; i < run.length; i++) {
        final a = view.project(sky.stars(starMap.way(run[i - 1])));
        final b = view.project(sky.stars(starMap.way(run[i])));
        if (a == null || b == null) continue;
        final long = (b - a).distance;
        // Leave the stars themselves free.
        final gap = math.min(long * .22, 5.5 + width);
        final along = long == 0 ? Offset.zero : (b - a) / long * gap;
        legs.add((a + along, b - along));
        total += long;
      }
    }
    if (!legs.any((l) => view.shows(l.$1, 60) || view.shows(l.$2, 60))) return;
    final paint = Paint()
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = colour;
    var left = total * Curves.easeInOut.transform(drawn);
    for (final (a, b) in legs) {
      final long = (b - a).distance;
      if (left <= 0) break;
      canvas.drawLine(a, Offset.lerp(a, b, math.min(1, left / math.max(1, long)))!, paint);
      left -= long;
    }
  }

  void _ring(Canvas canvas, SkyView view, SkyMoment sky, Sight sight) {
    if (sight.id == Sights.milkyWay.id) return;
    final p = view.project(skyGuide.wayTo(sight, sky));
    if (!view.shows(p, 40)) return;
    final radius = ringRadius(sight);
    final t = Curves.easeOutCubic.transform(motion.drawn);
    canvas.drawArc(
      Rect.fromCircle(center: p!, radius: radius + 10 * (1 - t)),
      -math.pi / 2,
      math.pi * 2 * t,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..color = sun.withValues(alpha: t),
    );
  }

  double ringRadius(Sight sight) => switch (sight.id) {
    'moon' => 10 * math.pow(motion.zoom, .7) + 9,
    'arundhati' => 12 + 3.4 * motion.zoom,
    _ => 15,
  };

  void _name(
    Canvas canvas,
    SkyView view,
    SkyMoment sky,
    Sight sight,
    List<Rect> taken, {
    bool strong = false,
  }) {
    final seen = strong ? motion.drawn : motion.shown(sight.id);
    if (seen < .02) return;
    final way = skyGuide.wayTo(sight, sky);
    if (way.z < 0) return;
    final p = view.project(way);
    if (!view.shows(p, 20)) return;
    final text = _names[(sight.id, strong)] ??= TextPainter(
      text: TextSpan(
        text: sight.name,
        style: (strong ? Type.bodyStrong : Type.smallStrong).copyWith(
          color: strong ? sun : const Color(0xFFE4ECFA),
          shadows: const [Shadow(color: Color(0xCC050B18), blurRadius: 6)],
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();

    final drop = _below(view, sky, sight, p!) + 9;
    var at = Offset(p.dx - text.width / 2, p.dy + drop);
    at = Offset(at.dx.clamp(8, math.max(8, view.size.width - text.width - 8)), at.dy);
    final box = (at & text.size).inflate(3);
    if (box.top < clear.top || box.bottom > view.size.height - clear.bottom) return;
    // Two names never lie on one another: the one that came first stays.
    if (taken.any(box.overlaps)) return;
    taken.add(box);
    final edge = smoothstep(-6, 26, math.min(p.dx, view.size.width - p.dx));
    final alpha = seen * edge * (strong ? 1 : .86);
    if (alpha < .99) {
      canvas.saveLayer(box.inflate(8), Paint()..color = Colors.white.withValues(alpha: alpha));
      text.paint(canvas, at);
      canvas.restore();
    } else {
      text.paint(canvas, at);
    }
  }

  /// How far down the lowest part of [sight] reaches from its middle [p].
  double _below(SkyView view, SkyMoment sky, Sight sight, Offset p) {
    if (sight.lines.isEmpty) return sight == motion.picked ? ringRadius(sight) : 6;
    var low = 0.0;
    for (final star in sight.all) {
      final at = view.project(sky.stars(starMap.way(star)));
      if (at != null) low = math.max(low, at.dy - p.dy);
    }
    return low;
  }

  @override
  bool shouldRepaint(FigurePainter old) =>
      old.motion != motion ||
      old.sun != sun ||
      old.scaler != scaler ||
      old.names != names ||
      old.clear != clear;
}

/// What lies under a finger at [spot], if it has a name.
Sight? sightAt(Offset spot, SkyView view, SkyMoment sky, StarMap map) {
  const reach = 30.0;
  Sight? best;
  var least = double.infinity;
  for (final sight in Sights.all) {
    if (sight.id == Sights.milkyWay.id) continue;
    final needs = sight.planet == null && sight != Sights.moon ? sight.needs : -5;
    if (visible(needs.toDouble(), sky.faintest) < .1) continue;
    if (skyGuide.wayTo(sight, sky).z < 0) continue;
    var near = double.infinity;
    if (sight.all.isEmpty) {
      final p = view.project(skyGuide.wayTo(sight, sky));
      if (p != null) near = (p - spot).distance;
    }
    for (final star in sight.stars) {
      final p = view.project(sky.stars(map.way(star)));
      if (p != null) near = math.min(near, (p - spot).distance);
    }
    // A star with a name of its own goes before the figure it belongs to.
    if (sight.lines.isEmpty) near -= 8;
    for (final run in sight.lines) {
      for (var i = 1; i < run.length; i++) {
        final a = view.project(sky.stars(map.way(run[i - 1])));
        final b = view.project(sky.stars(map.way(run[i])));
        if (a != null && b != null) near = math.min(near, _toLine(spot, a, b));
      }
    }
    if (near < least) {
      least = near;
      best = sight;
    }
  }
  return least < reach ? best : null;
}

double _toLine(Offset p, Offset a, Offset b) {
  final along = b - a;
  final long = along.distanceSquared;
  final t = long == 0 ? 0.0 : clamp01(((p.dx - a.dx) * along.dx + (p.dy - a.dy) * along.dy) / long);
  return (p - (a + along * t)).distance;
}
