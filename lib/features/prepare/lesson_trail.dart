import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/flora.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';

/// What grows, stands or falls on one stretch of the trail of lessons.
enum Country {
  heights(Matter.snow),
  pass(Color(0xFFDCD5CB)),
  camp(Color(0xFFBFCB8E)),
  river(Color(0xFFC9CFA0)),
  snowfield(Color(0xFFF1F6FA)),
  rains(Color(0xFF9CC07A)),
  bugyal(Color(0xFFB9D07F)),
  sky(Color(0xFFE6D9A8));

  const Country(this.ground);

  final Color ground;

  static const _of = {
    'altitude-sickness': heights,
    'layering': pass,
    'packing-a-rucksack': camp,
    'crossing-a-river': river,
    'walking-on-snow': snowfield,
    'monsoon-trails': rains,
    'leave-no-trace': bugyal,
    'reading-the-mountain-sky': sky,
  };

  /// The country a lesson is about. A new lesson starts out in a meadow.
  static Country of(String lessonId) => _of[lessonId] ?? bugyal;
}

/// Where everything is on a trail of [count] lessons, each [leg] high.
class TrailLayout {
  TrailLayout({required this.width, required this.leg, required this.count, this.side = 20});

  /// The land is [width] wide, and the trail keeps [side] away from its edges.
  final double width, leg, side;
  final int count;

  static const stone = 78.0;

  /// Stones take turns left and right, so that the words beside them do too.
  static bool isLeft(int i) => i.isEven;

  /// Room above the first stretch, for the walker to come in.
  static const head = 44.0;

  double get height => head + leg * count + 30;

  /// Where the stretch of a stone begins.
  double top(int i) => head + leg * i;

  /// The foot of a stone.
  Offset foot(int i) => Offset(
    isLeft(i) ? side + stone / 2 + 8 : width - side - stone / 2 - 8,
    top(i) + 30 + stone * 1.35,
  );

  late final Path trail = () {
    // It comes out from under the snow of the header.
    var from = Offset(lerp(side - 20, width - side + 20, .62), 16);
    final path = Path()..moveTo(from.dx, from.dy);
    for (var i = 0; i <= count; i++) {
      final to = i < count ? foot(i) : Offset(width * .5, height + 10);
      // Across in one go, so that it is clear of the words below it.
      final bend = (to.dy - from.dy) * .72;
      path.cubicTo(from.dx, from.dy + bend, to.dx, to.dy - bend, to.dx, to.dy);
      from = to;
    }
    return path;
  }();

  late final _metric = trail.computeMetrics().first;

  /// How far along the trail each stone is.
  late final List<double> _marks = () {
    final marks = <double>[];
    var d = 0.0;
    for (var i = 0; i < count; i++) {
      final y = foot(i).dy;
      while (d < _metric.length && _metric.getTangentForOffset(d)!.position.dy < y) {
        d += 3;
      }
      marks.add(d);
    }
    return marks;
  }();

  /// Where somebody waits who is about to go to the stone [i]: on the bend
  /// above it, clear of its words.
  static double before(int i) => i - .38;

  /// Where the walker is at [at] stones.
  Offset walker(double at) {
    final last = count - 1.0;
    final i = at.floor().clamp(-1, count - 1);
    final a = i < 0 ? 0.0 : _marks[i];
    final b = i + 1 < count ? _marks[i + 1] : (at > last ? _metric.length : _marks[count - 1]);
    final d = lerp(a, b, at - i);
    return _metric.getTangentForOffset(d.clamp(0.0, _metric.length))!.position;
  }
}

/// The land the trail runs through, seen from above and a little from the
/// front, as on a hand-drawn map. Painted once and kept.
class TrailLandPainter extends CustomPainter {
  TrailLandPainter(this.layout, this.lands, {required this.night, required this.words});

  final TrailLayout layout;
  final List<Country> lands;
  final bool night;

  /// Where there is something to read: nothing may grow there.
  final List<Rect> words;

  Light get _light => night ? Light.at(20.6) : Light.at(10);

  /// The colour the trail begins in, so that what lies above can flow into it.
  static Color groundOf(Country land, {required bool night}) => night
      ? Color.lerp(Light.at(20.6).flat(land.ground), const Color(0xFF0A131A), .35)!
      : Color.lerp(Light.at(10).flat(land.ground), land.ground, .6)!;

  double _borderY(int i, double x) =>
      layout.top(i) + 14 + math.sin(x / 47 + i * 2.1) * 9 + math.sin(x / 21 + i) * 4;

  double _riverY(int i) => layout.top(i + 1) - 24;

  @override
  void paint(Canvas canvas, Size size) {
    final light = _light;
    canvas.clipRect(Offset.zero & size);
    for (final (i, land) in lands.indexed) {
      final edge = Path()..moveTo(0, i == 0 ? 0 : _borderY(i, 0));
      for (var x = 6.0; x <= size.width + 6; x += 6) {
        edge.lineTo(x, i == 0 ? 0 : _borderY(i, x));
      }
      edge
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      final color = groundOf(land, night: night);
      if (i > 0) {
        // A darker lip where one kind of ground ends.
        canvas.drawPath(
          edge.shift(const Offset(0, -4)),
          Paint()..color = Color.lerp(color, const Color(0xFF13242E), .14)!,
        );
      }
      canvas.drawPath(edge, Paint()..color = color);
    }
    for (final (i, land) in lands.indexed) {
      if (land == Country.river) _river(canvas, size, light, _riverY(i));
    }
    _path(canvas, light);
    for (final (i, land) in lands.indexed) {
      _things(canvas, size, light, land, i);
    }
  }

  void _path(Canvas canvas, Light light) {
    final earth = night ? light.flat(Matter.trail) : Matter.trail;
    Paint band(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    canvas
      ..drawPath(layout.trail, band(25, Color.lerp(earth, const Color(0xFF6B4F38), .3)!))
      ..drawPath(layout.trail, band(20, earth));
  }

  void _river(Canvas canvas, Size size, Light light, double y) {
    final water = Path()..moveTo(-10, y - 20);
    for (var x = 0.0; x <= size.width + 10; x += 10) {
      water.lineTo(x, y + math.sin(x / 60) * 9 - 15);
    }
    for (var x = size.width + 10; x >= -10; x -= 10) {
      water.lineTo(x, y + math.sin(x / 60 + .4) * 9 + 15);
    }
    water.close();
    final blue = light.flat(Matter.river);
    canvas
      ..drawPath(
        water,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = Color.lerp(light.flat(Matter.sand), blue, .2)!,
      )
      ..drawPath(water, Paint()..color = blue);
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8
      ..color = Colors.white.withValues(alpha: night ? .25 : .7);
    for (var x = 12.0; x < size.width; x += 43) {
      final at = Offset(x, y + math.sin(x / 60) * 9 + (x ~/ 43).isEven.toSign * 6);
      canvas.drawLine(at, at.translate(16, -2), ripple);
    }
  }

  // ------------------------------------------------- what stands on the land

  /// Places for [count] things on the stretch [i], clear of the trail, the
  /// stone and the words, from back to front.
  List<Offset> _spots(Noise n, int i, int count, {double room = 26, double tall = 40}) {
    final spots = <Offset>[];
    for (var tries = 0; tries < count * 14 && spots.length < count; tries++) {
      final at = Offset(
        n.range(6, layout.width - 6),
        layout.top(i) + n.range(tall * .7 + 18, layout.leg + 8),
      );
      final body = Rect.fromLTWH(at.dx - room * .55, at.dy - tall, room * 1.1, tall + 4);
      if (words.any(body.overlaps)) continue;
      if (lands[i] == Country.river && (at.dy - _riverY(i)).abs() < 30) continue;
      final foot = layout.foot(i);
      if (Rect.fromLTRB(foot.dx - 50, foot.dy - 112, foot.dx + 62, foot.dy + 14).overlaps(body)) {
        continue;
      }
      if (spots.any((other) => (other - at).distance < room)) continue;
      if (_nearTrail(body)) continue;
      spots.add(at);
    }
    return spots..sort((a, b) => a.dy.compareTo(b.dy));
  }

  late final List<Offset> _trailDots = [
    for (final metric in layout.trail.computeMetrics())
      for (var d = 0.0; d < metric.length; d += 12) metric.getTangentForOffset(d)!.position,
  ];

  bool _nearTrail(Rect body) {
    final wide = body.inflate(15);
    return _trailDots.any(wide.contains);
  }

  void _things(Canvas canvas, Size size, Light light, Country land, int i) {
    final n = Noise(i * 31 + 5);
    final low = light;
    void grove(Flora flora, int count, double tall, {bool snowy = false, bool bloom = false}) {
      final grove = Grove(material: Grove.materialOf(flora), snowy: snowy);
      for (final at in _spots(n, i, count, tall: tall)) {
        final h = tall * n.range(.75, 1.1);
        flora == Flora.conifer ? grove.conifer(at, h, n) : grove.round(at, h, n, bloom: bloom);
      }
      grove.paint(canvas, low);
    }

    void boulders(int count, Color rock) {
      for (final at in _spots(n, i, count, room: 20, tall: 14)) {
        _boulder(canvas, light, at, n.range(9, 20), rock, snow: land == Country.heights);
      }
    }

    void drifts(int count) {
      final shade = Paint()..color = light.shaded(Matter.snow).withValues(alpha: night ? .35 : .22);
      for (final at in _spots(n, i, count, room: 34, tall: 10)) {
        final w = n.range(26, 62);
        canvas.drawPath(
          Path()
            ..moveTo(at.dx - w / 2, at.dy)
            ..quadraticBezierTo(at.dx, at.dy - 9, at.dx + w / 2, at.dy)
            ..quadraticBezierTo(at.dx, at.dy - 3, at.dx - w / 2, at.dy),
          shade,
        );
      }
    }

    void tufts(int count, Color color) {
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.7
        ..color = color;
      for (final at in _spots(n, i, count, room: 14, tall: 10)) {
        for (final lean in const [-3.5, 0.0, 3.5]) {
          canvas.drawLine(at, at.translate(lean, -7 - n.range(0, 3)), pen);
        }
      }
    }

    switch (land) {
      case Country.heights:
        drifts(7);
        boulders(4, Matter.rock(Rock.granite));
      case Country.pass:
        boulders(8, Matter.rock(Rock.slate));
        for (final at in _spots(n, i, 1, room: 44, tall: 56)) {
          Landmarks.chorten(canvas, light, at, 50);
        }
      case Country.camp:
        tufts(9, light.flat(Matter.meadow));
        for (final (k, at) in _spots(n, i, 3, room: 52, tall: 34).indexed) {
          Landmarks.tent(
            canvas,
            light,
            at,
            44,
            const [Color(0xFFF07F37), Color(0xFF2F73BD), Color(0xFFFFC426)][k],
            0,
          );
        }
      case Country.river:
        tufts(6, light.flat(Matter.meadow));
        boulders(6, Matter.rock(Rock.granite));
      case Country.snowfield:
        drifts(4);
        grove(Flora.conifer, 7, 54, snowy: true);
      case Country.rains:
        grove(Flora.broadleaf, 6, 50);
        _rain(canvas, size, n, i);
      case Country.bugyal:
        tufts(8, light.flat(Matter.meadow));
        for (final at in _spots(n, i, 16, room: 12, tall: 8)) {
          _flower(canvas, light, at, n.next());
        }
      case Country.sky:
        tufts(7, light.flat(Matter.dryGrass));
        for (final at in _spots(n, i, 1, room: 86, tall: 48)) {
          final pole = Paint()
            ..color = light.shaded(Matter.wood)
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round;
          final a = at.translate(-40, 0), b = at.translate(42, 3);
          canvas
            ..drawLine(a, a.translate(0, -44), pole)
            ..drawLine(b, b.translate(0, -40), pole);
          Landmarks.prayerFlags(
            canvas,
            light,
            a.translate(0, -43),
            b.translate(0, -39),
            flag: 9,
            time: 1,
          );
        }
    }
  }

  void _boulder(Canvas canvas, Light light, Offset at, double w, Color rock, {bool snow = false}) {
    final body = Path()
      ..moveTo(at.dx - w * .6, at.dy)
      ..lineTo(at.dx - w * .42, at.dy - w * .5)
      ..lineTo(at.dx + w * .08, at.dy - w * .72)
      ..lineTo(at.dx + w * .5, at.dy - w * .34)
      ..lineTo(at.dx + w * .62, at.dy)
      ..close();
    canvas
      ..drawOval(
        Rect.fromCenter(center: at.translate(w * .1, 1), width: w * 1.5, height: w * .3),
        Paint()..color = const Color(0xFF13242E).withValues(alpha: .13),
      )
      ..drawPath(body, Paint()..color = light.shaded(rock))
      ..drawPath(
        Path()
          ..moveTo(at.dx - w * .6, at.dy)
          ..lineTo(at.dx - w * .42, at.dy - w * .5)
          ..lineTo(at.dx + w * .08, at.dy - w * .72)
          ..lineTo(at.dx - w * .06, at.dy)
          ..close(),
        Paint()..color = light.lit(snow ? Matter.snow : rock),
      );
  }

  void _rain(Canvas canvas, Size size, Noise n, int i) {
    final drop = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = (night ? Colors.white : const Color(0xFF2F73BD)).withValues(alpha: .28);
    for (var k = 0; k < 34; k++) {
      final at = Offset(n.range(0, size.width), layout.top(i) + n.range(26, layout.leg));
      if (words.any((rect) => rect.contains(at))) continue;
      canvas.drawLine(at, at.translate(-3, 11), drop);
    }
  }

  void _flower(Canvas canvas, Light light, Offset at, double pick) {
    final petal = light.flat(
      pick < .35
          ? const Color(0xFFD9468F)
          : pick < .7
          ? const Color(0xFFFFD34D)
          : const Color(0xFF7D6BD1),
    );
    canvas.drawLine(
      at,
      at.translate(0, -7),
      Paint()
        ..strokeWidth = 1.4
        ..color = light.shaded(Matter.meadow),
    );
    final paint = Paint()..color = petal;
    for (var k = 0; k < 5; k++) {
      final a = k * math.pi * 2 / 5;
      canvas.drawCircle(at.translate(math.cos(a) * 2.5, -8.5 + math.sin(a) * 2.2), 1.9, paint);
    }
    canvas.drawCircle(at.translate(0, -8.5), 1.5, Paint()..color = light.lit(Colors.white));
  }

  @override
  bool shouldRepaint(TrailLandPainter old) =>
      old.night != night || old.layout != layout || old.lands.length != lands.length;
}

extension on bool {
  int get toSign => this ? 1 : -1;
}

/// The walker on the trail, in a layer of its own so that the land need not be
/// painted again.
class TrailWalkerPainter extends CustomPainter {
  TrailWalkerPainter(this.layout, this.at, {required this.night}) : super(repaint: at);

  final TrailLayout layout;
  final Animation<double> at;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final p = layout.walker(at.value);
    final ahead = layout.walker(at.value + .05);
    canvas.drawOval(
      Rect.fromCenter(center: p.translate(0, 1), width: 30, height: 7),
      Paint()..color = const Color(0xFF071219).withValues(alpha: .2),
    );
    Landmarks.trekker(
      canvas,
      Light.at(night ? 17 : 10),
      p,
      50,
      at.value * 34,
      faceRight: ahead.dx >= p.dx,
    );
  }

  @override
  bool shouldRepaint(TrailWalkerPainter old) => old.layout != layout || old.night != night;
}
