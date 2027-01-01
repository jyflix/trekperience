import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import '../../domain/sky/bodies.dart';
import '../../domain/sky/sights.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/star_map.dart';
import '../../domain/sky/turn.dart';
import 'moon_disc.dart';
import 'sky_light.dart';
import 'sky_map.dart';
import 'sky_motion.dart';
import 'sky_view.dart';

/// The sky itself: the air, the Milky Way, the stars and what wanders between
/// them. Repaints when [motion] moves, and only then.
class StarPainter extends CustomPainter {
  StarPainter(this.motion) : super(repaint: motion);

  final SkyMotion motion;

  static final _batches = StarBatch.sort(starMap);
  static final _positions = Float32List(starMap.haze.length ~/ 3 * 2);
  static final _colours = Int32List(starMap.haze.length ~/ 3);

  @override
  void paint(Canvas canvas, Size size) {
    final view = motion.view(size);
    final sky = motion.sky;
    final light = SkyLight.of(sky);
    canvas.clipRect(Offset.zero & size);
    _air(canvas, view, light);
    _milkyWay(canvas, view, sky);
    _stars(canvas, view, sky);
    if (motion.trail.abs() > .6) _trails(canvas, view, sky);
    _haze(canvas, view, light);
    _wanderers(canvas, view, sky, light);
  }

  // ---------------------------------------------------------------- the air

  static const _round = 36, _heights = [-.35, 0.0, .07, .15, .26, .4, .6, .85, 1.15, math.pi / 2];

  void _air(Canvas canvas, SkyView view, SkyLight light) {
    canvas
      ..drawRect(Offset.zero & view.size, Paint()..color = light.middle)
      ..drawVertices(_dome(view, _heights, light.at), BlendMode.dst, Paint());
  }

  /// The air is thick near the ground and swallows the faint stars there.
  void _haze(Canvas canvas, SkyView view, SkyLight light) {
    const heights = [-.35, 0.0, .06, .13, .22, .36];
    const thick = [.9, .82, .5, .24, .08, .0];
    canvas.drawVertices(
      _dome(view, heights, (azimuth, altitude) {
        final k = thick[heights.indexOf(altitude)];
        return light.at(azimuth, altitude).withValues(alpha: k);
      }),
      BlendMode.dst,
      Paint(),
    );
  }

  ui.Vertices _dome(
    SkyView view,
    List<double> heights,
    Color Function(double azimuth, double altitude) colour,
  ) {
    final corners = <Offset>[];
    final colours = <Color>[];
    for (final height in heights) {
      for (var i = 0; i <= _round; i++) {
        final azimuth = i / _round * 2 * math.pi;
        final way = wayTowards(azimuth, height);
        corners.add(view.throwTo(way));
        final behind = view.ahead.dot(way) < SkyView.behind;
        colours.add(behind ? const Color(0x00000000) : colour(azimuth, height));
      }
    }
    return ui.Vertices(
      VertexMode.triangles,
      corners,
      colors: colours,
      indices: [
        for (var h = 0; h < heights.length - 1; h++)
          for (var i = 0; i < _round; i++) ...[
            h * (_round + 1) + i,
            h * (_round + 1) + i + 1,
            (h + 1) * (_round + 1) + i,
            (h + 1) * (_round + 1) + i,
            h * (_round + 1) + i + 1,
            (h + 1) * (_round + 1) + i + 1,
          ],
      ],
    );
  }

  // ---------------------------------------------------------- the Milky Way

  void _milkyWay(Canvas canvas, SkyView view, SkyMoment sky) {
    final strength = smoothstep(4.0, 6.1, sky.faintest) * .8;
    if (strength < .02) return;
    final haze = starMap.haze, glow = starMap.hazeLight;
    final r = sky.stars.back(view.right);
    final u = sky.stars.back(view.up);
    final a = sky.stars.back(view.ahead);
    for (var i = 0; i < glow.length; i++) {
      final way = (x: haze[i * 3], y: haze[i * 3 + 1], z: haze[i * 3 + 2]);
      final f = a.dot(way);
      final k = 2 * view.scale / (1 + math.max(-.92, f));
      _positions[i * 2] = view.centre.dx + r.dot(way) * k;
      _positions[i * 2 + 1] = view.centre.dy - u.dot(way) * k;
      final shine = glow[i] / 255;
      final alpha = f < SkyView.behind ? 0.0 : strength * shine * (.55 + .45 * shine);
      // Bluish where it is thin, warm where it is dense.
      final warm = (shine * 255).round();
      _colours[i] =
          (alpha * 255).round() << 24 |
          (150 + warm * 86 ~/ 255) << 16 |
          (172 + warm * 52 ~/ 255) << 8 |
          (226 - warm * 20 ~/ 255);
    }
    canvas.drawVertices(
      ui.Vertices.raw(
        VertexMode.triangles,
        _positions,
        colors: _colours,
        indices: starMap.hazeMesh,
      ),
      BlendMode.dst,
      Paint()..blendMode = BlendMode.plus,
    );
  }

  // --------------------------------------------------------------- the stars

  void _stars(Canvas canvas, SkyView view, SkyMoment sky) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    final grow = math.pow(motion.zoom, .35).toDouble();
    for (final batch in _batches) {
      final seen = visible(batch.magnitude, sky.faintest);
      if (seen < .02) continue;
      final n = view.scatter(batch.ways, sky.stars, batch.room);
      if (n == 0) continue;
      final points = Float32List.sublistView(batch.room, 0, n);
      final radius = starRadius(batch.magnitude) * grow;
      if (batch.magnitude < 3) {
        for (final (wide, alpha) in const [(6.4, .03), (4.4, .05), (3.0, .09)]) {
          canvas.drawRawPoints(
            ui.PointMode.points,
            points,
            paint
              ..strokeWidth = radius * wide
              ..color = batch.colour.withValues(alpha: alpha * seen),
          );
        }
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        points,
        paint
          ..strokeWidth = radius * 2
          ..color = batch.colour.withValues(alpha: seen * batch.strength),
      );
    }
  }

  /// While the night is being turned, each of the brighter stars draws the arc
  /// it has just come along, as on a photograph with the shutter left open.
  void _trails(Canvas canvas, SkyView view, SkyMoment sky) {
    final trail = motion.trail;
    final turns = [
      for (var s = 0; s <= _steps; s++) s == 0 ? sky.stars : motion.starsBefore(trail * s / _steps),
    ];
    final points = [for (final turn in turns) _line(view, turn, _trailing)];
    final width = .9 * math.pow(motion.zoom, .3).toDouble();
    final strength = smoothstep(.5, 14, trail.abs()) * .5 * smoothstep(1, 4, sky.faintest);

    // All of them in one piece: each is a ribbon, bright along its middle and
    // clear at its edges, that gets finer and fainter the older it is.
    var n = 0;
    for (var i = 0; i < _trailing; i++) {
      var at = Offset.zero, seen = false;
      for (var s = 0; s <= _steps; s++) {
        final x = points[s][i * 2], y = points[s][i * 2 + 1];
        final shows = !x.isNaN;
        if (shows) at = Offset(x, y);
        final older = s < _steps ? points[s + 1] : points[s - 1];
        var way = Offset(older[i * 2], older[i * 2 + 1]) - at;
        if (s == _steps) way = -way;
        final long = way.distance;
        final left = 1 - s / _steps;
        final side = long > 0 && long.isFinite
            ? Offset(-way.dy, way.dx) / long * (width * (.5 + left * .7))
            : Offset.zero;
        final glow = shows && (seen || s == 0) ? strength * left * left : 0.0;
        seen = shows;
        for (final (edge, alpha) in [(at - side, 0.0), (at, glow), (at + side, 0.0)]) {
          _ribbons[n * 2] = edge.dx;
          _ribbons[n * 2 + 1] = edge.dy;
          _glow[n++] = (alpha * 255).round() << 24 | 0xDDE6FF;
        }
      }
    }
    canvas.drawVertices(
      ui.Vertices.raw(VertexMode.triangles, _ribbons, colors: _glow, indices: _mesh),
      BlendMode.dst,
      Paint(),
    );
  }

  /// How many of the brightest stars leave a trail, and of how many pieces.
  static final _trailing = math.min(260, starMap.count);
  static const _steps = 12;
  static final _ribbons = Float32List(_trailing * (_steps + 1) * 3 * 2);
  static final _glow = Int32List(_trailing * (_steps + 1) * 3);
  static final _mesh = Uint16List.fromList([
    for (var i = 0; i < _trailing; i++)
      for (var s = 0; s < _steps; s++)
        for (final side in const [0, 1])
          for (final corner in const [0, 1, 3, 1, 4, 3]) (i * (_steps + 1) + s) * 3 + side + corner,
  ]);

  static Float32List _line(SkyView view, Turn turn, int count) {
    final out = Float32List(count * 2);
    final ways = starMap.ways;
    for (var i = 0; i < count; i++) {
      final p = view.project(turn((x: ways[i * 3], y: ways[i * 3 + 1], z: ways[i * 3 + 2])));
      final seen = view.shows(p, 40);
      out[i * 2] = seen ? p!.dx : double.nan;
      out[i * 2 + 1] = seen ? p!.dy : double.nan;
    }
    return out;
  }

  // ------------------------------------------------- the Moon and the planets

  void _wanderers(Canvas canvas, SkyView view, SkyMoment sky, SkyLight light) {
    for (final sight in Sights.planets) {
      final planet = sight.planet!;
      final magnitude = planetMagnitude(planet, sky.days);
      final seen = visible(magnitude, sky.faintest);
      final p = view.project(sky.planet(planet));
      if (seen < .02 || !view.shows(p, 30)) continue;
      paintShiner(
        canvas,
        p!,
        radius: starRadius(magnitude) * 1.12,
        colour: planetColour(planet),
        strength: seen,
      );
    }
    final p = view.project(sky.moon);
    if (view.shows(p, 160)) {
      final sun = view.project((sky.moon + (sky.sun - sky.moon) * .02).unit);
      paintMoon(
        canvas,
        p!,
        radius: 10 * math.pow(motion.zoom, .7).toDouble(),
        lit: sky.lit,
        towardsSun: sun == null ? 0 : (sun - p).direction,
        glow: light.deep,
      );
    }
  }

  @override
  bool shouldRepaint(StarPainter old) => old.motion != motion;
}

/// How clearly a star of [magnitude] shows when [faintest] is the faintest
/// there is to see.
double visible(double magnitude, double faintest) => clamp01((faintest + .5 - magnitude) / 1.6);

double starRadius(double magnitude) =>
    .6 + math.pow(math.max(0, 5.3 - magnitude), 1.35).toDouble() * .2;

Color planetColour(Planet planet) => switch (planet) {
  Planet.mercury => const Color(0xFFE9DFD2),
  Planet.venus => const Color(0xFFFFFCEF),
  Planet.mars => const Color(0xFFFF9C6B),
  Planet.jupiter => const Color(0xFFFFF0D2),
  Planet.saturn => const Color(0xFFF6DFA6),
};

/// Blue-white to orange, gently: nobody sees neon stars.
Color starColour(double blueToRed) => switch (blueToRed) {
  < .1 => const Color(0xFFD3E0FF),
  < .6 => const Color(0xFFF6F6FF),
  < 1.15 => const Color(0xFFFFECCD),
  _ => const Color(0xFFFFCFA3),
};

/// A halo for each of the few colours a light can have. Tinting a white one
/// would make a phone paint it twice.
final _halos = <Color, Paint>{};

Paint _haloOf(Color colour) => _halos[colour] ??= Paint()
  ..shader = ui.Gradient.radial(
    Offset.zero,
    1,
    [
      for (final alpha in const [.4, .14, .03, .0]) colour.withValues(alpha: alpha),
    ],
    const [0, .22, .5, 1],
  );

/// One bright light with the softness the eye puts around it.
void paintShiner(
  Canvas canvas,
  Offset p, {
  required double radius,
  required Color colour,
  double strength = 1,
}) {
  final wide = radius * 7;
  canvas
    ..save()
    ..translate(p.dx, p.dy)
    ..scale(wide)
    ..drawCircle(
      Offset.zero,
      1,
      _haloOf(colour)..color = Colors.black.withValues(alpha: .75 * strength),
    )
    ..restore()
    ..drawCircle(p, radius, Paint()..color = colour.withValues(alpha: strength))
    ..drawCircle(p, radius * .6, Paint()..color = Colors.white.withValues(alpha: .8 * strength));
}

/// Stars of about the same brightness and colour, which a phone can draw in one
/// go.
class StarBatch {
  StarBatch._(this.magnitude, this.colour, this.ways) : room = Float32List(ways.length ~/ 3 * 2);

  /// The brightest stars are left out: each of them is drawn by itself, by the
  /// layer that makes them twinkle.
  static const ownLight = 1.7;

  static List<StarBatch> sort(StarMap map) {
    final groups = <(int, Color), List<int>>{};
    for (var i = 0; i < map.count; i++) {
      final magnitude = map.magnitudes[i];
      if (magnitude < ownLight) continue;
      (groups[((magnitude / .45).floor(), starColour(map.colours[i]))] ??= []).add(i);
    }
    return [
      for (final MapEntry(key: (step, colour), value: stars) in groups.entries)
        StarBatch._(
          (step + .5) * .45,
          colour,
          Float32List.fromList([
            for (final i in stars)
              for (var k = 0; k < 3; k++) map.ways[i * 3 + k],
          ]),
        ),
    ];
  }

  final double magnitude;
  final Color colour;
  final Float32List ways;

  /// Where the places on the screen are written, again and again.
  final Float32List room;

  double get strength => lerp(1, .62, clamp01((magnitude - 1.6) / 3.2));
}
