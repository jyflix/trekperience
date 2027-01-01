import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show Noise, lerp;
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import 'skyline.dart';

/// The land of a [Skyline], cut once for a given height and then only moved.
/// Colours follow an atlas: green in the plains, brown above the trees, white
/// over 5,000 m.
class SkylineLand {
  SkylineLand(this.skyline, {required this.height, this.headroom = .84}) {
    for (final hill in skyline.hills) {
      _pieces.add(_cut(hill));
    }
  }

  final Skyline skyline;

  /// From the baseline to the top of the sky.
  final double height;

  /// Share of the height the highest hill takes.
  final double headroom;
  final _pieces = <({Rect bounds, Path land, Path shade, Path trail})>[];

  /// Height above the sea and its colour.
  static const _tints = [
    (0.0, Color(0xFF7DA65A)),
    (1200.0, Color(0xFF9DB667)),
    (2600.0, Color(0xFFCDBF7C)),
    (3500.0, Color(0xFFBB9470)),
    (4300.0, Color(0xFF9D97A4)),
    (4900.0, Color(0xFFE9EEF3)),
    (5600.0, Color(0xFFFBFDFF)),
  ];

  /// Distance down from the top of the sky for a height above the sea.
  double yOf(double metres) => height - metres / skyline.topM * height * headroom;

  double surfaceAt(double x) => yOf(skyline.heightAt(x));

  ({Rect bounds, Path land, Path shade, Path trail}) _cut(SkylineHill hill) {
    final from = hill.from, to = hill.to;
    final steps = math.max(40, ((to - from) / 2.5).ceil());
    final xs = [for (var i = 0; i <= steps; i++) lerp(from, to, i / steps)];
    final ys = [for (final x in xs) yOf(hill.heightAt(x))];
    final land = Path()..moveTo(from, height);
    for (var i = 0; i < xs.length; i++) {
      land.lineTo(xs[i], ys[i]);
    }
    land
      ..lineTo(to, height)
      ..close();

    final trail = Path()..moveTo(hill.left, yOf(hill.heightAt(hill.left)));
    for (var i = 0; i < xs.length; i++) {
      if (xs[i] > hill.left && xs[i] < hill.right) trail.lineTo(xs[i], ys[i]);
    }
    return (
      bounds: Rect.fromLTRB(from, 0, to, height),
      land: land,
      shade: _shade(xs, ys, hill.log.id.hashCode),
      trail: trail,
    );
  }

  /// The side of each crest that the morning has not reached: from the top down
  /// in a few folds, and back up along the skyline.
  Path _shade(List<double> xs, List<double> ys, int seed) {
    final noise = Noise(seed);
    final path = Path();
    final reach = (16 / (xs[1] - xs[0])).round();
    for (var i = reach; i < ys.length - reach; i++) {
      var isCrest = true;
      for (var k = 1; k <= reach && isCrest; k++) {
        isCrest = ys[i] < ys[i - k] && ys[i] <= ys[i + k];
      }
      if (!isCrest) continue;
      var end = i + 1;
      while (end < ys.length - 1 && ys[end + 1] >= ys[end] - .2) {
        end++;
      }
      path.moveTo(xs[i], ys[i]);
      for (var k = i; k <= end; k++) {
        path.lineTo(xs[k], ys[k]);
      }
      // Down the gully where the next hill begins, and back up the crease.
      final foot = math.min(end + 6, xs.length - 1);
      path
        ..lineTo(xs[end] + noise.range(1, 6), (ys[end] + height) / 2)
        ..lineTo(xs[foot], height)
        ..lineTo(xs[i] + noise.range(4, 16), height);
      final drop = height - ys[i];
      const folds = 5;
      for (var f = folds - 1; f > 0; f--) {
        path.lineTo(
          xs[i] + (f.isEven ? 1 : -1) * noise.range(2, 9) + f * 2.2,
          ys[i] + drop * f / folds,
        );
      }
      path.close();
    }
    return path;
  }

  /// The planned hill: only its line, in pencil.
  void paintAhead(Canvas canvas, Color pencil) {
    final hill = skyline.ahead;
    if (hill == null) return;
    final line = Path()..moveTo(hill.from, yOf(hill.heightAt(hill.from)));
    for (var x = hill.from; x <= hill.to; x += 2.5) {
      line.lineTo(x, yOf(hill.heightAt(x)));
    }
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = pencil;
    for (final metric in line.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 11) {
        canvas.drawPath(metric.extractPath(d, d + 5.5), dash);
      }
    }
  }

  /// Paints the hills that are in sight. The canvas is already where they
  /// stand; [view] is the part of it that shows.
  void paint(Canvas canvas, Rect view, Light light) {
    final sunny = _tint(light.lit), shady = _tint(light.shaded);
    for (final piece in _pieces) {
      if (!piece.bounds.overlaps(view)) continue;
      canvas
        ..drawPath(piece.land, sunny)
        ..save()
        ..clipPath(piece.land)
        ..drawPath(piece.shade, shady)
        ..restore();
    }
  }

  Paint _tint(Color Function(Color, [double]) lit) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [for (final (_, color) in _tints) lit(color, .05)],
      stops: [for (final (metres, _) in _tints) metres / _tints.last.$1],
    ).createShader(Rect.fromLTRB(0, yOf(_tints.last.$1), 1, height));

  /// The walked lines, solid up to [until] and faint beyond.
  void paintTrails(Canvas canvas, Rect view, double until, Color color) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final piece in _pieces) {
      if (!piece.bounds.overlaps(view)) continue;
      canvas.drawPath(
        piece.trail,
        line
          ..strokeWidth = 1.4
          ..color = color.withValues(alpha: .45),
      );
      if (until <= piece.bounds.left) continue;
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(piece.bounds.left, -40, until, height + 4))
        ..drawPath(
          piece.trail,
          line
            ..strokeWidth = 3
            ..color = color,
        )
        ..restore();
    }
  }
}

/// The skyline you can walk along. [at] is where the walker stands; the land
/// moves below them.
class SkylinePainter extends CustomPainter {
  SkylinePainter({
    required this.land,
    required this.at,
    required this.feet,
    required this.colors,
    required this.labels,
    required this.foot,
  }) : super(repaint: at);

  final SkylineLand land;
  final ValueListenable<({double x, bool isLeaving})> at;
  final bool feet;
  final ({Color ink, Color soft, Color line, Color far, Color ground}) colors;

  /// One under each hill, and one under the planned one if there is one. Laid
  /// out by whoever owns them.
  final List<TextPainter> labels;

  /// Room below the land for [labels].
  final double foot;

  /// Where the walker stands, as a share of the width. Left of the middle, so
  /// that more of the way ahead is in sight.
  static const anchor = .42;

  static final light = Light.at(7.6);

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height - foot;
    final x = at.value.x;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _farRidges(canvas, size, ground, x);
    for (final height in _heights(size, ground)) {
      _dots(canvas, size, height);
    }

    final shift = size.width * anchor - x;
    final view = Rect.fromLTWH(-shift, 0, size.width, ground);
    canvas
      ..save()
      ..translate(shift, ground - land.height);
    land
      ..paintAhead(canvas, colors.soft)
      ..paint(canvas, view, light)
      ..paintTrails(canvas, view, x, colors.ink);
    canvas.restore();

    canvas.drawRect(Rect.fromLTWH(0, ground - 1, size.width, 2), Paint()..color = colors.line);
    final skyline = land.skyline;
    for (final (i, hill) in [...skyline.hills, ?skyline.ahead].indexed) {
      final left = hill.middle + shift - labels[i].width / 2;
      if (left > size.width || left + labels[i].width < 0) continue;
      labels[i].paint(canvas, Offset(left, ground + 9));
    }
    Landmarks.trekker(
      canvas,
      light,
      Offset(size.width * anchor, ground - land.height + land.surfaceAt(x) + 1),
      32,
      x / 9,
      faceRight: !at.value.isLeaving,
    );
    for (final height in _heights(size, ground)) {
      _height(canvas, size, height);
    }
    canvas.restore();
  }

  /// A pale range that moves less than the hills, for depth.
  void _farRidges(Canvas canvas, Size size, double ground, double x) {
    final path = Path()..moveTo(0, ground);
    for (var sx = 0.0; sx <= size.width + 6; sx += 6) {
      final crest = math.pow(_range.layered((sx + x * .16) / 118 + 40, octaves: 3), 1.3) * .58;
      path.lineTo(sx, ground - land.height * (crest + .06));
    }
    canvas.drawPath(
      path
        ..lineTo(size.width, ground)
        ..close(),
      Paint()..color = colors.far,
    );
  }

  static final _range = Noise(41);

  /// Every thousand metres, and where that is on the canvas.
  Iterable<({int metres, double y})> _heights(Size size, double ground) sync* {
    for (var metres = 1000; metres <= land.skyline.topM * 1.05; metres += 1000) {
      yield (metres: metres, y: ground - land.height + land.yOf(metres.toDouble()));
    }
  }

  void _dots(Canvas canvas, Size size, ({int metres, double y}) height) {
    final line = Paint()
      ..color = colors.line
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, height.y), Offset(x + 3.5, height.y), line);
    }
  }

  /// In front of the hills, with a rim around the letters as on a map.
  void _height(Canvas canvas, Size size, ({int metres, double y}) height) {
    for (final isRim in const [true, false]) {
      final label = TextPainter(
        text: TextSpan(
          text: Format.altitude(height.metres, feet: feet),
          style: isRim
              ? Type.caption.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeJoin = StrokeJoin.round
                    ..strokeWidth = 3.4
                    ..color = colors.ground.withValues(alpha: .86),
                )
              : Type.caption.copyWith(color: colors.soft),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label
        ..paint(canvas, Offset(size.width - label.width - 12, height.y - label.height / 2))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(SkylinePainter old) =>
      old.land != land ||
      old.feet != feet ||
      old.colors != colors ||
      old.labels != labels ||
      old.at != at;
}
