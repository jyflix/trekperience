import 'dart:math' as math;
import 'dart:ui';

import 'flora.dart';
import 'landmarks.dart';
import 'light.dart';
import 'noise.dart';
import 'plates.dart';
import 'ridge.dart';
import 'scene_spec.dart';

/// What changes from frame to frame.
class SceneMoment {
  const SceneMoment({
    required this.light,
    this.time = 0,
    this.shift = Offset.zero,
    this.trekker,
    this.moonPhase = .62,
  });

  final Light light;

  /// Seconds, driving everything that moves on its own.
  final double time;

  /// Parallax, -1 to 1 on each axis. Near things move further than far ones.
  final Offset shift;

  /// Where the walkers are along the trail, 0-1. Null hides them.
  final double? trekker;

  /// 0 new, .5 full, 1 new again.
  final double moonPhase;

  SceneMoment _in(Light light) =>
      SceneMoment(light: light, time: time, shift: shift, trekker: trekker, moonPhase: moonPhase);
}

/// A [SceneSpec] laid out at a particular size. Building one is the expensive
/// part, so keep it and paint it many times. With [Plates] even that costs a
/// phone next to nothing: then only what moves is painted anew.
class Scene {
  Scene(this.spec, this.size) {
    _build();
  }

  final SceneSpec spec;
  final Size size;

  late final double horizon;
  final List<_Plane> _planes = [];
  late final Path _ground;
  late final List<Offset> _trail;
  late final List<(List<Offset>, double, double)> _stars;
  late final List<_Cloud> _clouds;
  late final List<(double, double, double)> _specks;
  final Path _tufts = Path();
  final Path _stones = Path();
  Path? _water;
  Rect _waterBounds = Rect.zero;
  late final Color _rock = Matter.rock(spec.rock);
  late final Color _soil = Matter.ground(spec.ground);

  double get _w => size.width;
  double get _h => size.height;
  bool _has(Landmark l) => spec.landmarks.contains(l);

  // ------------------------------------------------------------------ layout

  void _build() {
    final n = Noise(spec.seed);
    final right = n.next() > .5;
    double side(double x) => right ? x : 1 - x;
    final relief = .55 + spec.relief * .65;

    horizon =
        _h *
        switch (spec.land) {
          Landform.coast => .56,
          Landform.canyon => .60,
          _ => .64,
        };

    switch (spec.land) {
      case Landform.alpine:
        _alpine(n, side, relief);
      case Landform.rolling:
        _rolling(n, relief);
      case Landform.mesa:
        _mesa(n, side, relief);
      case Landform.canyon:
        _canyon(n, side, relief);
      case Landform.coast:
        _coast(n, side, relief);
      case Landform.jungle:
        _jungle(n, side, relief);
    }
    _foreground(n, side);
    _sky(n);
    _measure();
  }

  /// How much of everything can ever be seen, wherever the phone is tilted to.
  /// The foot of a range never is, for the next one stands before it.
  void _measure() {
    final sway = _h * .05;
    double lowest(Iterable<double> heights) => heights.fold(0, math.max);
    final near = [for (var i = 0; i <= 40; i++) _groundAt(lerp(-.1, 1.1, i / 40) * _w)];
    var hidden = lowest(near) + _h * .01;
    for (final plane in _planes.reversed) {
      final ridge = plane.ridge;
      if (ridge == null) continue;
      final side = _w * plane.shift + 2;
      final woods = [for (final g in plane.groves) g.bounds.top];
      plane.area = Rect.fromLTRB(
        -side,
        // Turf lies along a skyline, and more of it the larger the picture is.
        [ridge.top - plane.headroom, ...woods].reduce(math.min) -
            math.max(3, size.shortestSide * .0075),
        _w + side,
        math.min(plane.clipTo ?? hidden + sway, _h * 1.05),
      );
      if (plane.clipTo != null) continue;
      hidden = math.min(
        hidden,
        lowest([
          for (final p in ridge.skyline)
            if (p.dx > -side * 2 && p.dx < _w + side * 2) p.dy,
        ]),
      );
    }

    final side = _w * .085 + 2;
    final ground = near.reduce(math.min) - _h * .012;
    _groundArea = Rect.fromLTRB(
      -side,
      _water == null ? ground : math.min(ground, _waterBounds.top),
      _w + side,
      _h * 1.04,
    );
    _nearArea = Rect.fromLTRB(
      -side,
      [
            ground,
            if (!_frame.bounds.isEmpty) _frame.bounds.top,
            if (_has(Landmark.temple)) _groundAt(_at(.76)) - _h * .24,
            if (_has(Landmark.monastery)) _groundAt(_at(.17)) - _h * .12,
            if (_has(Landmark.rootBridge)) _h * .64 - _w * .08,
          ].reduce(math.min) -
          3,
      _w + side,
      _h * 1.04,
    );
  }

  late final Rect _groundArea;
  late final Rect _nearArea;

  void _alpine(Noise n, double Function(double) side, double relief) {
    final snow = spec.snowline;
    _planes.add(
      _Plane(
        Ridge.alpine(
          n,
          size,
          base: horizon + _h * .05,
          height: _h * .46 * relief,
          depth: .62,
          snowline: math.max(snow, .25),
          crag: .13,
          peaks: [
            (side(.66), 1, .36),
            (side(.40), .74, .24),
            (side(.17), .60, .25),
            (side(.90), .64, .24),
            (side(-.08), .5, .25),
            (side(1.12), .6, .25),
            (side(.54), .68, .18),
          ],
        ),
        _rock,
        shift: .018,
        fog: .5,
      ),
    );
    _planes.add(
      _Plane(
        Ridge.alpine(
          n,
          size,
          base: horizon + _h * .09,
          height: _h * .27 * relief,
          depth: .36,
          snowline: snow * .62,
          crag: .17,
          peaks: [
            (side(.24), .92, .30),
            (side(.06), .74, .26),
            (side(.50), .58, .22),
            (side(.80), .70, .26),
            (side(1.04), .86, .24),
          ],
        ),
        Color.lerp(_rock, Matter.conifer, snow > .5 ? .12 : .34)!,
        shift: .034,
        fog: .55,
      ),
    );
    final hill = Ridge.rolling(
      n,
      size,
      base: horizon + _h * .15,
      height: _h * .17,
      depth: .17,
      waves: 2.4,
    );
    _planes.add(
      _Plane(
        hill,
        _rock,
        cover: spec.ground == Ground.snow ? Matter.snow : Color.lerp(_soil, Matter.conifer, .42),
        shift: .055,
        fog: .35,
        groves: [if (spec.flora != Flora.none) _along(n, hill, _h * .062, .17, density: .72)],
      ),
    );
  }

  void _rolling(Noise n, double relief) {
    if (spec.snowline > 0) {
      _planes.add(
        _Plane(
          Ridge.alpine(
            n,
            size,
            base: horizon + _h * .02,
            height: _h * .30 * relief,
            depth: .78,
            snowline: spec.snowline,
            crag: .15,
            peaks: [
              (.12, .7, .22),
              (.30, .94, .22),
              (.50, .78, .20),
              (.70, 1, .22),
              (.92, .8, .22),
              (-.1, .8, .2),
              (1.12, .8, .2),
            ],
          ),
          _rock,
          shift: .012,
          fog: .6,
        ),
      );
    }
    for (final (i, (depth, lift, tall, waves)) in const [
      (.60, .03, .25, 1.7),
      (.36, .09, .21, 1.9),
      (.15, .16, .17, 1.5),
    ].indexed) {
      final r = Ridge.rolling(
        n,
        size,
        base: horizon + _h * lift,
        height: _h * tall * relief,
        depth: depth,
        waves: waves,
      );
      _planes.add(
        _Plane(
          r,
          _rock,
          cover: Color.lerp(_soil, Matter.broadleaf, .10 + i * .07),
          shift: .02 + i * .018,
          fog: .5 - i * .08,
          groves: [
            if (spec.flora != Flora.none && i > 0) _sholas(n, r, depth, _h * (.026 + i * .014)),
          ],
        ),
      );
    }
  }

  void _mesa(Noise n, double Function(double) side, double relief) {
    List<(double, double, double)> tables(List<(double, double, double)> t) => [
      for (final (a, b, h) in t) (math.min(side(a), side(b)), math.max(side(a), side(b)), h),
    ];
    final green = Color.lerp(_soil, Matter.broadleaf, .25)!;
    _planes.add(
      _Plane(
        Ridge.mesa(
          n,
          size,
          base: horizon + _h * .05,
          height: _h * .30 * relief,
          depth: .66,
          tables: tables([(-.2, .14, .60), (.33, .56, .80), (.80, 1.2, .66)]),
        ),
        _rock,
        cover: Color.lerp(_rock, green, .45),
        shift: .018,
        fog: .55,
      ),
    );
    // One broad plateau, and the kind of thumb that stands beside Naneghat.
    final main = tables([(.44, .84, 1), (.13, .15, .62)]);
    final ridge = Ridge.mesa(
      n,
      size,
      base: horizon + _h * .12,
      height: _h * .37 * relief,
      depth: .30,
      tables: main,
    );
    final (l, r, _) = main.first;
    final from = (l + .03) * _w, to = (r - .03) * _w, unit = _h * .017;
    final stone = Color.lerp(_rock, const Color(0xFF9A8A76), .6)!;
    final hasFort = _has(Landmark.fort), hasFall = _has(Landmark.waterfall);
    _planes.add(
      _Plane(
        ridge,
        _rock,
        cover: Color.lerp(_rock, green, .55),
        shift: .036,
        fog: .5,
        headroom: hasFort ? unit * 6 : 0,
        built: !hasFort
            ? null
            : (canvas, light) =>
                  Landmarks.fort(canvas, light, ridge.heightAt, from, to, unit, stone, .3),
        moving: !hasFort && !hasFall
            ? null
            : (canvas, m) {
                if (hasFort) {
                  Landmarks.fortFlag(canvas, m.light, ridge.heightAt, from, to, unit, .3, m.time);
                }
                if (!hasFall) return;
                for (final (u, tall, wide, later, depth) in const [
                  (.86, .19, .016, 0.0, .2),
                  (.18, .14, .009, .4, .26),
                ]) {
                  final x = lerp(l, r, u) * _w;
                  Landmarks.waterfall(
                    canvas,
                    m.light,
                    Offset(x, ridge.heightAt(x)),
                    _h * tall,
                    _w * wide,
                    m.time + later,
                    depth,
                  );
                }
              },
      ),
    );
    final slope = Ridge.rolling(
      n,
      size,
      base: horizon + _h * .17,
      height: _h * .18,
      depth: .12,
      waves: 2,
    );
    _planes.add(
      _Plane(
        slope,
        _rock,
        cover: Color.lerp(_soil, Matter.broadleaf, .32),
        shift: .056,
        fog: .3,
        groves: [if (spec.flora != Flora.none) _sholas(n, slope, .12, _h * .05)],
      ),
    );
  }

  void _canyon(Noise n, double Function(double) side, double relief) {
    // Where a river runs, as on the Chadar, the walls come right down to it.
    final gorge = _has(Landmark.river);
    _planes.add(
      _Plane(
        Ridge.folded(
          n,
          size,
          base: horizon + _h * .03,
          height: _h * .38 * relief,
          depth: .64,
          snowline: spec.snowline,
          peaks: [
            (side(.52), 1, .30),
            (side(.30), .74, .24),
            (side(.76), .82, .24),
            (side(.06), .7, .26),
            (side(1.0), .72, .24),
          ],
        ),
        Color.lerp(_rock, const Color(0xFF9A7FA8), .28)!,
        shift: .016,
        fog: .5,
      ),
    );
    _planes.add(
      _Plane(
        Ridge.folded(
          n,
          size,
          base: horizon + _h * .12,
          height: _h * (gorge ? .60 : .36) * relief,
          depth: gorge ? .22 : .32,
          snowline: spec.snowline * .5,
          peaks: gorge
              ? [
                  (side(-.04), 1, .46),
                  (side(.16), .66, .24),
                  (side(1.02), .96, .44),
                  (side(.84), .58, .22),
                ]
              : [
                  (side(.02), 1, .36),
                  (side(.22), .62, .22),
                  (side(.98), .92, .34),
                  (side(.78), .5, .20),
                  (side(1.16), 1, .3),
                  (side(-.14), 1, .3),
                ],
        ),
        _rock,
        shift: .036,
        fog: .42,
      ),
    );
    if (_has(Landmark.monastery)) {
      final knoll = Ridge.alpine(
        n,
        size,
        base: horizon + _h * .16,
        height: _h * .20,
        depth: .16,
        crag: .2,
        peaks: [(side(.74), 1, .24), (side(.95), .5, .25), (side(.5), .2, .2)],
      );
      _planes.add(
        _Plane(
          knoll,
          Color.lerp(_rock, const Color(0xFFE8C9A0), .2)!,
          shift: .05,
          fog: .3,
          headroom: _h * .1,
          built: (canvas, light) {
            final x = side(.74) * _w;
            final foot = Offset(x, knoll.heightAt(x) + _h * .055);
            Landmarks.monastery(canvas, light, foot, _h * .22, .1);
          },
        ),
      );
    }
  }

  void _coast(Noise n, double Function(double) side, double relief) {
    final head = Ridge.rolling(
      n,
      size,
      base: horizon + _h * .012,
      height: _h * .13,
      depth: .66,
      waves: 1.4,
    );
    _planes.add(
      _Plane(
        head,
        _rock,
        cover: Color.lerp(_soil, Matter.broadleaf, .7),
        shift: .014,
        fog: .4,
        clipTo: horizon + 1,
      ),
    );
    _water = Path()..addRect(Rect.fromLTRB(-_w * .2, horizon, _w * 1.2, _h));
    _waterBounds = Rect.fromLTRB(-_w * .2, horizon, _w * 1.2, _h * .9);
    _planes.add(_Plane.water());
    // A laterite headland walks out of one side into the sea.
    final cliff = Ridge.mesa(
      n,
      size,
      base: _h * .80,
      height: _h * .33 * relief,
      depth: .12,
      tables: [if (side(1) > .5) (.84, 1.3, 1) else (-.3, .16, 1)],
    );
    _planes.add(
      _Plane(
        cliff,
        _rock,
        cover: Color.lerp(_rock, Matter.broadleaf, .42),
        shift: .05,
        fog: .15,
        clipTo: _h * .80,
        groves: [_coastPalms(n, cliff, side)],
      ),
    );
  }

  void _jungle(Noise n, double Function(double) side, double relief) {
    _planes.add(
      _Plane(
        Ridge.alpine(
          n,
          size,
          base: horizon + _h * .04,
          height: _h * .42 * relief,
          depth: .66,
          crag: .05,
          peaks: [
            (side(.30), .9, .5),
            (side(.62), .74, .4),
            (side(.94), 1, .44),
            (side(0), .8, .4),
          ],
        ),
        _rock,
        cover: Matter.broadleaf,
        shift: .018,
        fog: .55,
      ),
    );
    final wall = Ridge.alpine(
      n,
      size,
      base: horizon + _h * .14,
      height: _h * .50 * relief,
      depth: .28,
      crag: .06,
      peaks: [(side(-.06), 1, .46), (side(1.04), .88, .44), (side(.5), .16, .4)],
    );
    _planes.add(
      _Plane(
        wall,
        _rock,
        cover: Color.lerp(Matter.broadleaf, Matter.conifer, .3),
        shift: .038,
        fog: .45,
        groves: [_canopy(n, wall, .24, _h * .055)],
        moving: !_has(Landmark.waterfall)
            ? null
            : (canvas, m) {
                final x = side(.64) * _w;
                final top = wall.heightAt(x);
                Landmarks.waterfall(
                  canvas,
                  m.light,
                  Offset(x, top),
                  horizon + _h * .17 - top,
                  _w * .034,
                  m.time,
                  .12,
                );
              },
      ),
    );
  }

  // ------------------------------------------------------------- vegetation

  Grove _along(Noise n, Ridge r, double tall, double depth, {double density = 1}) {
    final g = Grove(
      material: Grove.materialOf(spec.flora),
      depth: depth,
      snowy: spec.ground == Ground.snow && spec.flora == Flora.conifer,
    );
    var x = -_w * .15;
    while (x < _w * 1.15) {
      final clump = n.at(x / _w * 7 + 3);
      if (clump > .62 - density * .4) {
        final foot = Offset(x, r.heightAt(x) + tall * n.range(.1, .55));
        _plant(g, foot, tall * n.range(.6, 1.15), n);
      }
      x += tall * n.range(.22, .46);
    }
    return g;
  }

  void _plant(Grove g, Offset foot, double tall, Noise n) {
    switch (spec.flora) {
      case Flora.conifer:
        g.conifer(foot, tall, n);
      case Flora.rhododendron:
        g.round(foot, tall * .8, n, bloom: true);
      case Flora.bamboo:
        g.bamboo(foot, tall * .9, n);
      case Flora.palm:
        g.palm(foot, tall * 1.2, n);
      case Flora.broadleaf:
      case Flora.blossom:
        g.round(foot, tall * .85, n);
      case Flora.none:
        break;
    }
  }

  /// Forest gathered in the folds of grassland hills, as sholas do.
  Grove _sholas(Noise n, Ridge r, double depth, double unit) {
    final g = Grove(
      material: spec.flora == Flora.blossom ? Matter.broadleaf : Grove.materialOf(spec.flora),
      depth: depth,
    );
    for (var c = 0; c < 5; c++) {
      final cx = n.range(-.08, 1.08) * _w;
      for (var i = 0; i < 9; i++) {
        final x = cx + n.range(-1, 1) * unit * 2.6;
        final y = r.heightAt(x) + unit * n.range(.3, 1.9);
        if (spec.flora == Flora.conifer) {
          g.conifer(Offset(x, y), unit * n.range(.8, 1.3), n);
        } else {
          g.round(
            Offset(x, y),
            unit * n.range(.7, 1.1),
            n,
            bloom: spec.flora == Flora.rhododendron,
          );
        }
      }
    }
    return g;
  }

  Grove _canopy(Noise n, Ridge r, double depth, double unit) {
    final g = Grove(material: Matter.broadleaf, depth: depth);
    for (var x = -_w * .12; x < _w * 1.12; x += unit * .8) {
      final y0 = r.heightAt(x);
      for (var row = 0; row < 4; row++) {
        final y = y0 + unit * (.5 + row * 1.5) + n.range(-.3, .3) * unit;
        if (y > horizon + _h * .16) break;
        g.round(Offset(x + n.range(-.5, .5) * unit, y), unit * n.range(.8, 1.25), n);
      }
    }
    return g;
  }

  Grove _coastPalms(Noise n, Ridge cliff, double Function(double) side) {
    final g = Grove(material: Grove.materialOf(Flora.palm), depth: .1);
    for (var i = 0; i < 6; i++) {
      final x = side(.86 + i * .05 + n.range(-.02, .02)) * _w;
      g.palm(Offset(x, cliff.heightAt(x) + _h * .01), _h * n.range(.09, .15), n);
    }
    return g;
  }

  // -------------------------------------------------------------- foreground

  late final Grove _frame;
  Grove? _blooms;
  late final double _groundTop;
  late final bool _mirror;
  late final bool _stream;

  double _groundAt(double x) {
    final u = x / _w;
    final lean = _mirror ? 1 - u : u;
    return _h * (.835 - .045 * lean + .012 * math.sin(u * 6.2 + spec.seed));
  }

  void _foreground(Noise n, double Function(double) side) {
    _mirror = side(1) < .5;
    _groundTop = _h * .78;
    final edge = Path()..moveTo(-_w * .2, _h * 1.1);
    for (var i = 0; i <= 40; i++) {
      final x = lerp(-.2, 1.2, i / 40) * _w;
      final rough = spec.ground == Ground.scree ? (n.at(i * .9) - .5) * _h * .014 : 0.0;
      edge.lineTo(x, _groundAt(x) + rough);
    }
    _ground = edge
      ..lineTo(_w * 1.2, _h * 1.1)
      ..close();

    // The trail: wide at our feet, a thread where it meets the hills. Beside a
    // stream it keeps to one bank; on a frozen river the ice is the trail.
    _stream = _has(Landmark.river) && spec.ground != Ground.ice;
    final start = side(_stream ? .54 : .34);
    final bend = side(_stream ? .72 : .66), end = side(.56);
    _trail = [
      for (var i = 0; i <= 30; i++)
        () {
          final t = i / 30;
          final x = lerp(lerp(start, bend, t), lerp(bend, end, t), t);
          final far = lerp(_h * 1.03, _groundAt(end * _w) + _h * .002, math.pow(t, .62).toDouble());
          return Offset(x * _w + math.sin(t * 7) * _w * .022 * (1 - t), far);
        }(),
    ];

    _layWater(n, side);

    final g = Grove(
      material: Grove.materialOf(spec.flora),
      snowy: spec.ground == Ground.snow && spec.flora == Flora.conifer,
    );
    if (spec.flora != Flora.none && spec.land != Landform.coast) {
      for (final (u, tall) in [
        (side(.035), .40),
        (side(.125), .27),
        (side(.975), .30),
        (side(-.05), .5),
        (side(1.06), .42),
      ]) {
        final x = u * _w;
        _plant(
          g,
          Offset(x, _groundAt(x) + _h * n.range(.02, .09)),
          _h * tall * (spec.flora == Flora.conifer ? 1 : .62) * n.range(.9, 1.08),
          n,
        );
      }
    }
    _frame = g;

    final meadow = spec.ground == Ground.meadow || spec.ground == Ground.forestFloor;
    if (meadow) {
      for (var i = 0; i < 90; i++) {
        final x = n.range(-.1, 1.1) * _w;
        final t = math.pow(n.next(), .7).toDouble();
        final y = lerp(_groundAt(x) + 2, _h, t);
        final b = _h * lerp(.006, .024, t);
        if (!_isOpen(Offset(x, y))) continue;
        _tufts
          ..moveTo(x - b * .5, y)
          ..quadraticBezierTo(x - b * .5, y - b * .6, x - b * .8, y - b)
          ..quadraticBezierTo(x - b * .2, y - b * .6, x, y)
          ..quadraticBezierTo(x + b * .1, y - b * .8, x + b * .5, y - b * 1.2)
          ..quadraticBezierTo(x + b * .4, y - b * .5, x + b * .5, y)
          ..close();
      }
    }
    if (spec.flora == Flora.blossom) {
      final f = Grove(material: Matter.meadow);
      const colors = [Color(0xFFE85D8A), Color(0xFFFFD34D), Color(0xFF8F7BE0), Color(0xFFFDFDFD)];
      f.flowers(
        Rect.fromLTRB(-_w * .1, _groundTop + _h * .035, _w * 1.1, _h * 1.0),
        n,
        150,
        _h * .018,
        colors.first,
        open: _isOpen,
      );
      _blooms = f;
      _bloomSets = [
        for (final c in colors.skip(1))
          Grove(material: Matter.meadow)..flowers(
            Rect.fromLTRB(-_w * .1, _groundTop + _h * .035, _w * 1.1, _h * 1.0),
            n,
            90,
            _h * .016,
            c,
            open: _isOpen,
          ),
      ];
    }
    if (spec.ground == Ground.scree || spec.ground == Ground.sand || spec.ground == Ground.snow) {
      final count = spec.ground == Ground.scree ? 46 : 9;
      for (var i = 0; i < count; i++) {
        final x = n.range(-.08, 1.08) * _w;
        final t = n.next();
        final y = lerp(_groundAt(x) + _h * .012, _h, t);
        final s = _h * lerp(.004, .024, t) * n.range(.6, 1.3);
        if (!_isOpen(Offset(x, y))) continue;
        _stones.addPolygon([
          Offset(x - s, y),
          Offset(x - s * .7, y - s * .7),
          Offset(x + s * .1, y - s),
          Offset(x + s * .9, y - s * .5),
          Offset(x + s * 1.1, y),
        ], true);
      }
    }
  }

  List<Grove> _bloomSets = const [];

  /// Whether something can grow or lie at [p]: not in water, not on the path.
  bool _isOpen(Offset p) {
    if (_has(Landmark.river) && (_water?.contains(p) ?? false)) return false;
    for (var i = 1; i < _trail.length; i++) {
      final near = _trail[i - 1], far = _trail[i];
      if (p.dy > near.dy || p.dy < far.dy) continue;
      final along = (near.dy - p.dy) / math.max(.001, near.dy - far.dy);
      final x = lerp(near.dx, far.dx, along);
      return (p.dx - x).abs() > _trailHalf((i - 1 + along) / (_trail.length - 1));
    }
    return true;
  }

  /// Half the width of the path, [t] of the way to the hills.
  double _trailHalf(double t) => _w * lerp(.075, .0022, math.pow(t, .55).toDouble());

  void _layWater(Noise n, double Function(double) side) {
    if (_has(Landmark.lake)) {
      final l = side(.10), r = side(.98);
      final a = math.min(l, r) * _w, b = math.max(l, r) * _w;
      final y = horizon + _h * .115, t = _h * .115;
      final p = Path()..moveTo(a, y + t * .36);
      p
        ..cubicTo(a + (b - a) * .1, y - t * .12, a + (b - a) * .3, y + t * .02, a + (b - a) * .5, y)
        ..cubicTo(a + (b - a) * .75, y - t * .04, b + _w * .02, y + t * .08, b, y + t * .42)
        ..cubicTo(
          b - (b - a) * .08,
          y + t * .98,
          a + (b - a) * .66,
          y + t * .84,
          a + (b - a) * .46,
          y + t * .98,
        )
        ..cubicTo(a + (b - a) * .22, y + t * 1.14, a - _w * .02, y + t * .86, a, y + t * .36)
        ..close();
      _water = p;
      _waterBounds = p.getBounds();
      _planes.add(_Plane.water());
    } else if (_has(Landmark.river)) {
      // A river (or its ice) comes at us out of the valley.
      final ice = spec.ground == Ground.ice;
      final topY = horizon + _h * .125, bottom = _h * 1.06;
      double mid(double t) => ice
          ? (side(.52) + math.sin(t * 5.4 + 1) * .15 * (1 - t * .25)) * _w
          : side(lerp(.47, .02, t) + math.sin(t * 6 + 1) * .06 * (1 - t * .6)) * _w;
      double half(double t) => lerp(.012, ice ? .46 : .22, math.pow(t, 1.55).toDouble()) * _w;
      final left = <Offset>[], right = <Offset>[];
      for (var i = 0; i <= 26; i++) {
        final t = i / 26;
        final y = lerp(topY, bottom, math.pow(t, 1.25).toDouble());
        left.add(Offset(mid(t) - half(t), y));
        right.add(Offset(mid(t) + half(t), y));
      }
      _water = Path()..addPolygon([...left, ...right.reversed], true);
      _waterBounds = _water!.getBounds();
    }
  }

  void _sky(Noise n) {
    _stars = [
      for (var i = 0; i < 9; i++)
        (
          [
            for (var j = 0; j < 13; j++)
              Offset(n.next() * _w, math.pow(n.next(), 1.3) * horizon * .95),
          ],
          n.range(.4, 1.5) * size.shortestSide * .0026,
          n.next() * 6.28,
        ),
    ];
    final count = switch (spec.air) {
      Air.clear => 2,
      Air.cloud || Air.snow => 5,
      _ => 6,
    };
    _clouds = [
      for (var i = 0; i < count; i++)
        _Cloud(
          n,
          x: (i + n.next() * .8) / count * 1.5,
          y: n.range(.08, spec.air == Air.clear ? .42 : .62) * horizon,
          w: _w * n.range(.26, .58),
          speed: n.range(.0016, .0042),
        ),
    ];
    final specks = switch (spec.air) {
      Air.snow => 74,
      Air.rain => 84,
      _ => 26,
    };
    _specks = [for (var i = 0; i < specks; i++) (n.next(), n.next(), n.next())]
      ..sort((a, b) => a.$3.compareTo(b.$3));
  }

  /// Far, middling and near specks, each with the depth they are drawn at. One
  /// size at a time lets the phone draw seventy flakes as quickly as three.
  Iterable<(List<(double, double, double)>, double)> get _depths sync* {
    final third = (_specks.length / 3).ceil();
    for (var i = 0; i < 3; i++) {
      yield (_specks.sublist(i * third, math.min(_specks.length, (i + 1) * third)), (i + .5) / 3);
    }
  }

  // ------------------------------------------------------------------- paint

  /// With [plates] whatever stands still is taken from there.
  void paint(Canvas canvas, SceneMoment now, [Plates? plates]) {
    final m = now._in(now.light.tied);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);

    _paintSky(canvas, m, plates);
    for (final plane in _planes) {
      if (plane.isWater) {
        _paintWater(canvas, m, plates);
        continue;
      }
      _paintPlane(canvas, plane, m, plates);
      _paintHaze(canvas, plane, m);
    }

    final near = Offset(m.shift.dx * _w * .085, m.shift.dy * _h * .03);
    canvas
      ..save()
      ..translate(near.dx, near.dy);
    _paintGround(canvas, m, plates);
    canvas.restore();

    _paintAir(canvas, m);
    canvas.restore();
  }

  void _paintSky(Canvas canvas, SceneMoment m, Plates? plates) {
    final light = m.light;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, _w, _h),
      Paint()
        ..shader = Gradient.linear(
          Offset.zero,
          Offset(0, horizon),
          [light.skyTop, light.skyMid, light.skyLow],
          const [0, .58, 1],
        ),
    );

    final clear = switch (spec.air) {
      Air.clear => 1.0,
      Air.cloud => .7,
      Air.mist || Air.snow => .25,
      Air.rain => .08,
    };
    if (light.night > .15) {
      final paint = Paint()..strokeCap = StrokeCap.round;
      canvas
        ..save()
        ..translate(m.shift.dx * _w * .006, 0);
      for (final (stars, r, phase) in _stars) {
        final twinkle = .62 + .38 * math.sin(m.time * 1.3 + phase);
        canvas.drawPoints(
          PointMode.points,
          stars,
          paint
            ..strokeWidth = r * 2
            ..color = const Color(0xFFFDFBFF)
                .withValues(alpha: (light.night - .15) * clear * twinkle),
        );
      }
      canvas.restore();
      // Now and then, if you wait, a meteor.
      final cycle = m.time % 11;
      if (cycle < .9 && clear > .6 && light.night > .8) {
        final t = cycle / .9;
        final from = Offset(_w * .72, horizon * .12), to = Offset(_w * .34, horizon * .44);
        final head = Offset.lerp(from, to, t)!;
        final tail = Offset.lerp(from, to, math.max(0, t - .22))!;
        canvas.drawLine(
          tail,
          head,
          Paint()
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round
            ..shader = Gradient.linear(tail, head + const Offset(.01, .01), [
              const Color(0x00FFFFFF),
              Color.fromRGBO(255, 255, 255, math.sin(t * math.pi)),
            ]),
        );
      }
    }

    if (light.sunUp) {
      final p = light.body(size, horizon, sun: true) + Offset(m.shift.dx * _w * .008, 0);
      final r = size.shortestSide * .052;
      final low = 1 - math.sin(clamp01(light.sunTravel) * math.pi);
      final glow = size.shortestSide * (.42 + .5 * low);
      canvas.drawCircle(
        p,
        glow,
        Paint()
          ..shader = Gradient.radial(
            p,
            glow,
            [
              light.direct.withValues(alpha: (.5 + .3 * low) * clear),
              light.direct.withValues(alpha: .14 * clear),
              light.direct.withValues(alpha: 0),
            ],
            const [0, .42, 1],
          ),
      );
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFFBEA),
            const Color(0xFFFFCB45),
            low * .9,
          )!.withValues(alpha: .2 + .8 * clear),
      );
    }
    if (light.night > .2) {
      final t = light.moonTravel;
      if (t > -.05 && t < 1.05) {
        _paintMoon(canvas, m, light.body(size, horizon, sun: false), clear);
      }
    }

    for (final c in _clouds) {
      c.paint(canvas, m, size, plates);
    }
  }

  void _paintMoon(Canvas canvas, SceneMoment m, Offset p, double clear) {
    final r = size.shortestSide * .036;
    final a = smoothstep(.2, .8, m.light.night) * (.25 + .75 * clear);
    canvas.drawCircle(
      p,
      r * 5,
      Paint()
        ..shader = Gradient.radial(p, r * 5, [
          const Color(0xFFDCE6FF).withValues(alpha: .28 * a),
          const Color(0x00DCE6FF),
        ]),
    );
    final phase = m.moonPhase % 1;
    final waxing = phase < .5;
    final k = math.cos(phase * 2 * math.pi); // 1 new, -1 full
    final disc = Path()
      ..moveTo(p.dx, p.dy - r)
      ..arcToPoint(Offset(p.dx, p.dy + r), radius: Radius.circular(r), clockwise: waxing)
      ..arcToPoint(
        Offset(p.dx, p.dy - r),
        radius: Radius.elliptical(math.max(.01, k.abs() * r), r),
        clockwise: waxing ? k < 0 : k > 0,
      );
    canvas
      ..drawCircle(p, r, Paint()..color = const Color(0xFF8FA2CC).withValues(alpha: .16 * a))
      ..drawPath(disc, Paint()..color = const Color(0xFFF7F4E6).withValues(alpha: a));
  }

  void _paintPlane(Canvas canvas, _Plane plane, SceneMoment m, Plates? plates) {
    canvas
      ..save()
      ..translate(m.shift.dx * _w * plane.shift, m.shift.dy * _h * plane.shift * .5);
    if (plane.clipTo != null) {
      canvas.clipRect(Rect.fromLTRB(-_w * .3, -_h, _w * 1.3, plane.clipTo!));
    }
    void land(Canvas canvas) {
      plane.ridge!.paint(canvas, m.light, plane.rock, fog: plane.fog, cover: plane.cover);
      plane.built?.call(canvas, m.light);
    }

    void woods(Canvas canvas) {
      for (final g in plane.groves) {
        g.paint(canvas, m.light);
      }
    }

    if (plane.moving case final moving?) {
      // Trees stand before a waterfall.
      plates.keep(canvas, plane, plane.area, land);
      moving(canvas, m);
      if (plane.groves.isNotEmpty) plates.keep(canvas, (plane, 'woods'), plane.area, woods);
    } else {
      plates.keep(canvas, plane, plane.area, (canvas) {
        land(canvas);
        woods(canvas);
      });
    }
    canvas.restore();
  }

  void _paintHaze(Canvas canvas, _Plane plane, SceneMoment m) {
    if (plane.clipTo != null) return;
    final strength = switch (spec.air) {
      Air.clear => .26,
      Air.cloud => .36,
      Air.mist => .86,
      Air.snow => .5,
      Air.rain => .58,
    };
    final y = plane.ridge!.base;
    final tall = _h * (spec.air == Air.mist ? .24 : .14);
    final drift = math.sin(m.time * .12 + plane.shift * 90) * _w * .03;
    final rect = Rect.fromLTRB(-_w * .1, y - tall, _w * 1.1, y + _h * .05);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.linear(
          rect.topCenter + Offset(drift, 0),
          rect.bottomCenter,
          [
            m.light.haze.withValues(alpha: 0),
            m.light.haze.withValues(alpha: strength * (plane.ridge!.depth * .6 + .34)),
            m.light.haze.withValues(alpha: 0),
          ],
          const [0, .74, 1],
        ),
    );
    if (spec.air == Air.mist || spec.air == Air.rain) {
      for (var i = 0; i < 2; i++) {
        final c = Offset(
          ((i * .6 + plane.shift * 9 + m.time * .006) % 1.4 - .2) * _w,
          y - tall * (.35 + i * .3),
        );
        final r = Rect.fromCenter(center: c, width: _w * .7, height: _h * .12);
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..scale(1, r.height / r.width)
          ..drawCircle(
            Offset.zero,
            r.width / 2,
            Paint()
              ..shader = Gradient.radial(Offset.zero, r.width / 2, [
                m.light.haze.withValues(alpha: strength * .6),
                m.light.haze.withValues(alpha: 0),
              ]),
          )
          ..restore();
      }
    }
  }

  void _paintWater(Canvas canvas, SceneMoment m, Plates? plates) {
    final water = _water;
    if (water == null) return;
    final light = m.light;
    final b = _waterBounds;
    final sea = spec.land == Landform.coast;
    final tone = sea ? Matter.sea : Matter.lake;
    final shift = Offset(m.shift.dx * _w * .05, 0);
    canvas
      ..save()
      ..translate(shift.dx, 0)
      ..clipPath(water)
      ..drawRect(
        b.inflate(2),
        Paint()
          ..shader = Gradient.linear(
            b.topCenter,
            b.bottomCenter,
            [
              Color.lerp(light.lit(tone, sea ? .5 : .2), light.skyLow, .45)!,
              light.flat(tone),
              light.shaded(tone),
            ],
            const [0, .5, 1],
          ),
      );

    // The hills, upside down.
    if (!sea) {
      canvas
        ..saveLayer(b.inflate(2), Paint()..color = const Color(0x70FFFFFF))
        ..translate(0, b.top * 2 + _h * .035)
        ..scale(1, -1);
      for (final p in _planes) {
        if (p.ridge != null) _paintPlane(canvas, p, m, plates);
      }
      canvas.restore();
    }

    // Light on moving water.
    final body = light.body(size, horizon, sun: light.sunUp);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final rows = sea ? 15 : 9;
    for (var i = 0; i < rows; i++) {
      final t = (i + .5) / rows;
      final y = lerp(b.top, b.bottom, math.pow(t, 1.25).toDouble());
      final len = _w * lerp(.05, .22, t);
      for (var k = 0; k < 4; k++) {
        final wander = math.sin(m.time * (.5 + t * .4) + i * 1.9 + k * 2.3);
        final x = ((k * .29 + i * .173) % 1.0) * _w * 1.1 + wander * _w * .018;
        canvas.drawLine(
          Offset(x - len / 2, y),
          Offset(x + len / 2, y),
          pen
            ..strokeWidth = lerp(.5, 2.2, t) * size.shortestSide / 390
            ..color = light.direct.withValues(
              alpha: (.10 + .12 * (wander * .5 + .5)) * (1 - light.night * .5),
            ),
        );
      }
      // The sun's road.
      final road = _w * lerp(.02, .14, t);
      final wobble = math.sin(m.time * 1.4 + i * 1.1) * road * .25;
      canvas.drawLine(
        Offset(body.dx - road / 2 + wobble, y),
        Offset(body.dx + road / 2 + wobble, y),
        pen
          ..strokeWidth = lerp(.8, 3, t) * size.shortestSide / 390
          ..color = light.direct.withValues(alpha: .34 * (1 - t * .4)),
      );
    }

    if (sea) {
      // Three lines of surf, sliding in and fading.
      for (var k = 0; k < 3; k++) {
        final t = (m.time * .07 + k / 3) % 1;
        final y = lerp(b.top + b.height * .55, _h * .86, t);
        final foam = Path();
        for (var i = 0; i <= 30; i++) {
          final x = lerp(-.1, 1.1, i / 30) * _w;
          final dy =
              math.sin(i * .7 + k * 2 + m.time * .6) * _h * .005 +
              math.sin(i * .23 + k) * _h * .011;
          i == 0 ? foam.moveTo(x, y + dy) : foam.lineTo(x, y + dy);
        }
        canvas.drawPath(
          foam,
          pen
            ..strokeWidth = _h * lerp(.002, .009, t)
            ..color = light.lit(Matter.snow).withValues(alpha: math.sin(t * math.pi) * .8),
        );
      }
    }
    canvas.restore();
  }

  /// A river, or its ice, without anything that moves on it.
  void _paintRiver(Canvas canvas, Light light) {
    final b = _waterBounds;
    final ice = spec.ground == Ground.ice;
    final tone = ice ? Matter.ice : Matter.river;
    canvas.drawPath(
      _water!,
      Paint()
        ..shader = Gradient.linear(
          b.topCenter,
          b.bottomCenter,
          [
            Color.lerp(light.lit(tone), light.skyLow, .35)!,
            light.flat(tone),
            light.shaded(Color.lerp(tone, const Color(0xFF1F6E8C), ice ? .25 : .1)!),
          ],
          const [0, .4, 1],
        ),
    );
    if (!ice) return;
    // Pressure cracks.
    canvas
      ..save()
      ..clipPath(_water!);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final n = Noise(spec.seed + 5);
    for (var i = 0; i < 15; i++) {
      final t = math.pow(n.next(), .7).toDouble();
      final y = lerp(b.top, _h, t);
      var p = Offset(b.center.dx + n.range(-.4, .4) * b.width * t, y);
      final crack = Path()..moveTo(p.dx, p.dy);
      for (var s = 0; s < 5; s++) {
        p += Offset(n.range(-.09, .09) * _w * (.3 + t), n.range(-.008, .03) * _h * (.3 + t));
        crack.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        crack,
        pen
          ..strokeWidth = lerp(.5, 1.8, t)
          ..color = light.lit(Matter.snow).withValues(alpha: .6),
      );
    }
    canvas.restore();
  }

  /// The ripples of a river, or a slow gleam that passes over its ice.
  void _paintFlow(Canvas canvas, SceneMoment m) {
    final light = m.light;
    final b = _waterBounds;
    canvas
      ..save()
      ..clipPath(_water!);
    if (spec.ground == Ground.ice) {
      final gleam = ((m.time * .05) % 1.6 - .3) * _w;
      canvas.drawRect(
        Rect.fromLTWH(gleam - _w * .2, b.top, _w * .4, b.height),
        Paint()
          ..shader = Gradient.linear(
            Offset(gleam - _w * .2, 0),
            Offset(gleam + _w * .2, 0),
            [const Color(0x00FFFFFF), light.direct.withValues(alpha: .22), const Color(0x00FFFFFF)],
            const [0, .5, 1],
          ),
      );
    } else {
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 26; i++) {
        final t = ((i * .137 + m.time * .045) % 1);
        final y = lerp(b.top, _h, math.pow(t, 1.3).toDouble());
        final x = b.center.dx + math.sin(i * 2.4 + t * 5) * b.width * .32 * t;
        final len = _w * lerp(.006, .07, t);
        canvas.drawLine(
          Offset(x - len / 2, y),
          Offset(x + len / 2, y + len * .06),
          pen
            ..strokeWidth = lerp(.5, 2.4, t)
            ..color = light.lit(Matter.snow).withValues(alpha: .42 * math.sin(t * math.pi)),
        );
      }
    }
    canvas.restore();
  }

  void _paintGround(Canvas canvas, SceneMoment m, Plates? plates) {
    final light = m.light;
    final river = _has(Landmark.river) && _water != null && spec.land != Landform.coast;
    if (river) {
      plates.keep(canvas, 'ground', _groundArea, (canvas) {
        _paintSoil(canvas, light);
        _paintRiver(canvas, light);
      });
      _paintFlow(canvas, m);
    }
    plates.keep(canvas, 'near', _nearArea, (canvas) {
      if (!river) _paintSoil(canvas, light);
      if (_has(Landmark.steps)) {
        _paintSteps(canvas, light);
      } else if (!river || _stream) {
        _paintTrail(canvas, light);
      }
      _paintNear(canvas, light);
    });

    // Whatever moves stands clear of the trees.
    if (_has(Landmark.temple)) {
      Landmarks.templeFlag(canvas, light, _on(.76), _h * .19, m.time);
    }
    if (_has(Landmark.tents)) {
      Landmarks.tent(canvas, light, _on(.70, .030), _w * .105, const Color(0xFFF29F38), m.time);
      Landmarks.tent(canvas, light, _on(.84, .052), _w * .135, const Color(0xFFE2572F), m.time + 1);
    }
    if (_has(Landmark.prayerFlags)) {
      final a = Offset(_at(.10), _groundAt(_at(.10)) - _h * .17);
      final b = Offset(_at(.60), _groundAt(_at(.60)) - _h * .085);
      final pole = Paint()
        ..color = light.shaded(Matter.wood)
        ..strokeWidth = math.max(1, _w * .006)
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(a.translate(0, -_h * .01), Offset(a.dx, _groundAt(a.dx) + _h * .02), pole)
        ..drawLine(b.translate(0, -_h * .01), Offset(b.dx, _groundAt(b.dx) + _h * .02), pole);
      Landmarks.prayerFlags(canvas, light, a, b, flag: _h * .030, time: m.time, sag: .10);
    }
    if (m.trekker case final walk?) _paintWalkers(canvas, m, walk);
  }

  /// Places along the edge of the near ground.
  double _at(double u) => (_mirror ? 1 - u : u) * _w;
  Offset _on(double u, [double sink = .012]) => Offset(_at(u), _groundAt(_at(u)) + _h * sink);

  void _paintSoil(Canvas canvas, Light light) {
    final soil = light.lit(_soil);
    canvas.drawPath(
      _ground,
      Paint()
        ..shader = Gradient.linear(
          Offset(0, _groundTop),
          Offset(0, _h),
          [
            Color.lerp(soil, light.haze, .16)!,
            light.flat(_soil),
            Color.lerp(light.flat(_soil), light.shaded(_soil), .6)!,
          ],
          const [0, .45, 1],
        ),
    );
  }

  /// Everything that lies, grows or was built on the near ground.
  void _paintNear(Canvas canvas, Light light) {
    canvas
      ..drawPath(
        _stones,
        Paint()
          ..color = light.flat(spec.ground == Ground.scree ? _rock : _soil).withValues(alpha: .85),
      )
      ..drawPath(_tufts, Paint()..color = light.shaded(_soil).withValues(alpha: .55));
    _blooms?.paint(canvas, light);
    for (final g in _bloomSets) {
      g.paint(canvas, light);
    }

    if (_has(Landmark.temple)) Landmarks.temple(canvas, light, _on(.76), _h * .19);
    if (_has(Landmark.monastery) && spec.land == Landform.canyon) {
      Landmarks.chorten(canvas, light, _on(.17, .03), _h * .12);
    }
    if (_has(Landmark.rootBridge)) {
      Landmarks.rootBridge(
        canvas,
        light,
        Offset(-_w * .02, _h * .74),
        Offset(_w * 1.02, _h * .72),
        _h * .045,
        Noise(spec.seed + 11),
      );
    }

    _frame.paint(canvas, light);
  }

  void _paintTrail(Canvas canvas, Light light) {
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i < _trail.length; i++) {
      final t = i / (_trail.length - 1);
      final half = _trailHalf(t);
      left.add(_trail[i].translate(-half, 0));
      right.add(_trail[i].translate(half, 0));
    }
    final snow = spec.ground == Ground.snow || spec.ground == Ground.ice;
    final path = Path()..addPolygon([...left, ...right.reversed], true);
    canvas.drawPath(
      path,
      Paint()
        ..color =
            (snow ? light.shaded(Matter.snow) : light.lit(Color.lerp(_soil, Matter.trail, .78)!))
                .withValues(alpha: snow ? .42 : .9),
    );
    if (snow) {
      // Bootprints, alternating.
      for (var i = 1; i < 26; i++) {
        final f = i / 26 * (_trail.length - 1);
        final k = f.floor();
        final p = Offset.lerp(_trail[k], _trail[math.min(k + 1, _trail.length - 1)], f - k)!;
        final t = f / (_trail.length - 1);
        final s = _w * lerp(.017, .0016, math.pow(t, .5).toDouble());
        canvas.drawOval(
          Rect.fromCenter(
            center: p.translate((i.isEven ? 1 : -1) * s * 1.1, 0),
            width: s * 1.1,
            height: s * .8,
          ),
          Paint()..color = light.shaded(const Color(0xFFAFC6E4)).withValues(alpha: .85),
        );
      }
    }
  }

  void _paintSteps(Canvas canvas, Light light) {
    for (var i = _trail.length - 1; i > 0; i--) {
      final t = i / (_trail.length - 1);
      final half = _w * lerp(.095, .006, math.pow(t, .55).toDouble());
      final p = _trail[i];
      final h = math.max(1.2, _h * lerp(.018, .0016, math.pow(t, .6).toDouble()));
      final sway = math.sin(i * 1.7) * half * .18;
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p.translate(sway, h * .5), width: half * 2, height: h),
            Radius.circular(h * .25),
          ),
          Paint()..color = light.shaded(const Color(0xFF9A948A)),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p.translate(sway, -h * .1), width: half * 2, height: h * .62),
            Radius.circular(h * .25),
          ),
          Paint()..color = light.lit(const Color(0xFFCFC8BA)),
        );
    }
  }

  void _paintWalkers(Canvas canvas, SceneMoment m, double progress) {
    for (var i = 2; i >= 0; i--) {
      final t = (progress - i * .11).clamp(0.0, 1.0);
      final f = lerp(.18, .97, t) * (_trail.length - 1);
      final k = f.floor().clamp(0, _trail.length - 2);
      final p = Offset.lerp(_trail[k], _trail[k + 1], f - k)!;
      final scale = lerp(.135, .020, math.pow(f / (_trail.length - 1), .62).toDouble());
      final ahead = _trail[k + 1].dx >= _trail[k].dx;
      Landmarks.trekker(
        canvas,
        m.light,
        p,
        _h * scale,
        m.time * 4.6 + i * 1.3,
        faceRight: ahead,
        jacket: const [Color(0xFFD92F45), Color(0xFF2B7FB8), Color(0xFF3B9468)][i],
      );
    }
  }

  void _paintAir(Canvas canvas, SceneMoment m) {
    final light = m.light;
    switch (spec.air) {
      case Air.snow:
        final paint = Paint()
          ..strokeCap = StrokeCap.round
          ..color = light.flat(Matter.snow).withValues(alpha: .92);
        for (final (specks, depth) in _depths) {
          canvas.drawPoints(PointMode.points, [
            for (final (x, y, z) in specks)
              Offset(
                ((x +
                            math.sin(m.time * .7 + x * 20) * .02 +
                            m.time * .008 * z +
                            m.shift.dx * z * .1) %
                        1.04) *
                    _w,
                ((y + m.time * lerp(.035, .10, z)) % 1.05) * _h,
              ),
          ], paint..strokeWidth = 2 * lerp(.7, 2.7, depth) * size.shortestSide / 390);
        }
      case Air.rain:
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..color = light.lit(const Color(0xFFE6F2F8)).withValues(alpha: .34);
        for (final (specks, depth) in _depths) {
          // As one path, for a phone draws loose lines one at a time.
          final drops = Path();
          for (final (x, y, z) in specks) {
            final len = _h * lerp(.02, .05, z);
            final fy = ((y + m.time * lerp(.9, 1.5, z)) % 1.1 - .05) * _h;
            final fx = ((x - fy / _h * .10) % 1.0) * _w;
            drops
              ..moveTo(fx, fy)
              ..lineTo(fx - len * .14, fy + len);
          }
          canvas.drawPath(
            drops,
            paint..strokeWidth = lerp(.5, 1.3, depth) * size.shortestSide / 390,
          );
        }
      case Air.clear || Air.cloud || Air.mist:
        if (light.night > .75 && (spec.land == Landform.mesa || spec.land == Landform.jungle)) {
          // Fireflies, as in the Sahyadri before the rains.
          for (final (x, y, z) in _specks) {
            final blink = math.pow(math.max(0, math.sin(m.time * (1 + z) + x * 30)), 3).toDouble();
            final p = Offset(
              (x + math.sin(m.time * .3 + y * 9) * .02) * _w,
              lerp(.62, .94, y) * _h + math.sin(m.time * .5 + x * 9) * _h * .01,
            );
            canvas
              ..drawCircle(
                p,
                5,
                Paint()..color = const Color(0xFFD8F26B).withValues(alpha: .18 * blink),
              )
              ..drawCircle(
                p,
                1.5,
                Paint()..color = const Color(0xFFF1FFB0).withValues(alpha: blink),
              );
          }
        } else if (light.night < .3) {
          _paintBirds(canvas, m);
        }
    }
  }

  /// Two or three griffons turning on a thermal.
  void _paintBirds(Canvas canvas, SceneMoment m) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, size.shortestSide * .0042)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = m.light.shaded(const Color(0xFF2A3038), .35);
    for (var i = 0; i < 3; i++) {
      final a = m.time * .16 + i * 2.1;
      final c = Offset(_w * (_mirror ? .66 : .34), horizon * .40);
      final p = c + Offset(math.cos(a) * _w * .15, math.sin(a) * horizon * .09 + i * _h * .012);
      final s = size.shortestSide * (.021 + .006 * math.sin(a) + i * .002);
      final bank = math.cos(a) * .35;
      final flap = math.sin(m.time * 1.1 + i * 2) * .18;
      canvas
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(bank)
        ..drawPath(
          Path()
            ..moveTo(-s, -s * (.18 + flap))
            ..quadraticBezierTo(-s * .45, -s * (.42 + flap * .6), 0, 0)
            ..quadraticBezierTo(s * .45, -s * (.42 + flap * .6), s, -s * (.18 + flap)),
          pen,
        )
        ..restore();
    }
  }
}

class _Plane {
  _Plane(
    Ridge this.ridge,
    this.rock, {
    this.cover,
    required this.shift,
    required this.fog,
    this.groves = const [],
    this.headroom = 0,
    this.built,
    this.moving,
    this.clipTo,
  }) : isWater = false;

  _Plane.water()
    : ridge = null,
      rock = const Color(0xFF000000),
      cover = null,
      shift = 0,
      fog = 0,
      groves = const [],
      headroom = 0,
      built = null,
      moving = null,
      clipTo = null,
      isWater = true;

  final Ridge? ridge;
  final Color rock;
  final Color? cover;
  final double shift;
  final double fog;
  final List<Grove> groves;

  /// What people built on it, and how far that stands out above the skyline.
  final void Function(Canvas canvas, Light light)? built;
  final double headroom;

  /// What moves on it by itself: a waterfall, a flag.
  final void Function(Canvas canvas, SceneMoment m)? moving;
  final double? clipTo;
  final bool isWater;

  /// The part of it that can ever be seen.
  Rect area = Rect.zero;
}

/// A flat-bottomed cloud cut from a few circles.
class _Cloud {
  _Cloud(Noise n, {required this.x, required this.y, required this.w, required this.speed}) {
    final h = w * .135;
    final puffs = 5 + (n.next() * 3).floor();
    var path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * .05, h * .60, w * .90, h * .40),
          Radius.circular(h * .2),
        ),
      );
    for (var i = 0; i < puffs; i++) {
      final t = (i + .5) / puffs;
      final r = h * (.24 + .56 * math.pow(math.sin(t * math.pi), 1.4)) * n.range(.82, 1.12);
      path = Path.combine(
        PathOperation.union,
        path,
        Path()..addOval(
          Rect.fromCenter(
            center: Offset(w * lerp(.14, .86, t), h * .86 - r * .55),
            width: r * 2.5,
            height: r * 2,
          ),
        ),
      );
    }
    _path = Path.combine(
      PathOperation.intersect,
      path,
      Path()..addRect(Rect.fromLTWH(-w, -h * 3, w * 3, h * 4)),
    );
    _tall = h;
  }

  final double x;
  final double y;
  final double w;
  final double speed;
  late final Path _path;
  late final double _tall;

  void paint(Canvas canvas, SceneMoment m, Size size, Plates? plates) {
    final light = m.light;
    final dx = ((x + m.time * speed) % 1.6 - .35) * size.width + m.shift.dx * size.width * .012;
    canvas
      ..save()
      ..translate(dx, y);
    plates.keep(
      canvas,
      this,
      _path.getBounds().inflate(1),
      (canvas) => canvas.drawPath(
        _path,
        Paint()
          ..shader = Gradient.linear(Offset(0, -_tall * .3), Offset(0, _tall), [
            light.lit(const Color(0xFFFFFFFF)).withValues(alpha: .88 - light.night * .5),
            Color.lerp(
              light.shaded(const Color(0xFFFFFFFF)),
              light.skyLow,
              .5,
            )!.withValues(alpha: .55 - light.night * .3),
          ]),
      ),
    );
    canvas.restore();
  }
}
