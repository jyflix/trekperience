import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../common/passport_paper.dart';
import '../../common/stamp_art.dart';
import '../../common/stamp_style.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'certificate_pen.dart';
import 'walk_line.dart';

/// The certificate of a finished trek, as far as the pen has come.
///
/// Everything is laid out once in a fixed box; painting only scales it. Keep an
/// art for as long as it is on screen and [dispose] it after.
class CertificateArt {
  /// [struckOn] is the day on the stamp, the same as in the passport.
  CertificateArt({
    required this.log,
    required this.trek,
    required this.name,
    required DateTime struckOn,
    required bool feet,
  }) : stamp = StampArt(trek, struckOn, feet: feet),
       _hill = _hillOf(log, trek) {
    _words = [
      _write(name, Type.display.vary(weight: 740), 30, 284, 247),
      _write('finished', Type.body, 14, 200, 273, color: BookPaint.inkSoft),
      _write(trek.name, Type.display.vary(weight: 720), 27, 290, 302),
      _write(trek.devanagari, Type.hindi(17), 17, 240, 331),
    ];
    _figures = [
      for (final (i, (value, label)) in [
        (Format.altitude(log.maxAltitudeM, feet: feet), 'highest'),
        (Format.km(log.distanceKm), 'on foot'),
        (Format.date(log.startedAt), 'first day'),
      ].indexed) ...[
        _write(value, Type.figure(21, weight: 700), 21, 94, 364, x: 64.0 + 106 * i),
        _write(label, Type.small, 12.5, 94, 382, x: 64.0 + 106 * i, color: BookPaint.inkSoft),
      ],
    ];
    _small = _lay(
      'A keepsake from Trekperience.\nNot an official document.',
      Type.small.copyWith(fontSize: 12.5, color: BookPaint.inkSoft),
    );
  }

  final TrekLog log;
  final Trek trek;
  final String name;
  final StampArt stamp;

  static const box = Size(340, 500);

  /// When the stamp comes down, on the same clock as [paint].
  static const struck = .955;

  static final _edge = const StoneBorder(foot: 20).getOuterPath((Offset.zero & box).deflate(5));
  static final _inner = const StoneBorder(foot: 14).getOuterPath((Offset.zero & box).deflate(12));
  static const _foot = 176.0;

  final Path _hill;
  late final List<Written> _words, _figures;
  late final TextPainter _small;

  void dispose() {
    for (final word in [..._words, ..._figures]) {
      word.text.dispose();
    }
    _small.dispose();
    stamp.dispose();
  }

  /// Draws it as it is at [t], 0 blank paper and 1 done.
  void paint(Canvas canvas, double t) {
    double part(double from, double to) => clamp01((t - from) / (to - from));
    Offset? pen;

    canvas
      ..save()
      ..clipPath(_edge);
    paintPaper(canvas, Offset.zero & box, seed: trek.name.length);
    canvas.clipPath(_inner);
    _paintLand(canvas, part(.34, .48));
    canvas.restore();

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = BookPaint.ink;
    final around = part(0, .24);
    pen = drawnPart(canvas, _edge, around, line..strokeWidth = 4) ?? pen;
    drawnPart(canvas, _inner, around, line..strokeWidth = 1.2);

    canvas
      ..save()
      ..clipPath(_inner);
    pen = drawnPart(canvas, _hill, part(.22, .4), line..strokeWidth = 2.4) ?? pen;
    canvas.restore();
    pen =
        paintGarland(
          canvas,
          part(.4, .54),
          width: box.width,
          top: _foot + 10,
          isHimalayan: trek.region.isHimalayan,
        ) ??
        pen;

    const starts = [.52, .655, .69, .79];
    const ends = [.66, .695, .795, .845];
    for (final (i, word) in _words.indexed) {
      pen = word.paint(canvas, part(starts[i], ends[i])) ?? pen;
    }
    for (final (i, figure) in _figures.indexed) {
      pen = figure.paint(canvas, part(.835 + i * .014, .865 + i * .014)) ?? pen;
    }

    final foot = part(.9, .95);
    if (foot > 0) {
      canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: foot));
      _small.paint(canvas, Offset(30, 446 - _small.height / 2));
      canvas.restore();
    }
    _paintStamp(canvas, part(.91, struck), part(struck, 1));
    if (pen != null && t < 1) paintPencil(canvas, pen);
  }

  void _paintLand(Canvas canvas, double t) {
    if (t <= 0) return;
    final solid = Path.from(_hill)
      ..lineTo(box.width, _foot + 30)
      ..lineTo(0, _foot + 30)
      ..close();
    final ink = stamp.style.ink;
    canvas
      ..drawCircle(
        Offset(box.width * .3, lerp(130, 92, Curves.easeOut.transform(t))),
        19,
        Paint()..color = const Color(0xFFFFC426).withValues(alpha: t),
      )
      ..drawPath(solid, Paint()..color = BookPaint.paper)
      ..drawPath(solid, Paint()..color = ink.withValues(alpha: .24 * t))
      ..drawRect(
        Rect.fromLTRB(0, _foot + 5, box.width, _foot + 30),
        Paint()..color = BookPaint.paper,
      );
  }

  void _paintStamp(Canvas canvas, double falling, double dry) {
    if (falling <= 0) return;
    final near = lerp(1.9, 1, Curves.easeIn.transform(falling));
    canvas
      ..saveLayer(null, Paint()..color = Colors.black.withValues(alpha: clamp01(falling * 1.3)))
      ..translate(266, 443)
      ..rotate(stamp.style.tilt)
      ..scale(near * 97 / StampStyle.box.width)
      ..translate(-100, -100);
    stamp.paint(canvas, wet: falling < 1 ? 1 : 1 - dry);
    canvas.restore();
  }

  /// What was walked, as the skyline in the arch of the stone.
  static Path _hillOf(TrekLog log, Trek trek) {
    final line = WalkLine.of(log, trek);
    const steps = 90;
    final heights = [for (var i = 0; i <= steps; i++) line.altitudeAt(i / steps)];
    final low = heights.reduce(math.min), high = heights.reduce(math.max);
    final path = Path();
    for (final (i, height) in heights.indexed) {
      final x = box.width * i / steps;
      // The arch is narrow where the peak goes, so the ends stay low.
      final y = lerp(_foot - 8, 72, (height - low) / math.max(1, high - low));
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path;
  }

  static Written _write(
    String text,
    TextStyle style,
    double size,
    double room,
    double y, {
    double? x,
    Color color = BookPaint.ink,
  }) {
    final wide = {for (final v in style.fontVariations ?? const <FontVariation>[]) v.axis: v.value};
    var painter = _lay(text, style.copyWith(fontSize: size, color: color, height: 1.2));
    // Narrower letters first, smaller ones only when that is not enough.
    for (var width = (wide['wdth'] ?? 100) - 8; painter.width > room && width >= 75; width -= 8) {
      painter.dispose();
      painter = _lay(
        text,
        style.copyWith(fontSize: size, color: color, height: 1.2).vary(width: width),
      );
    }
    if (painter.width > room) {
      final smaller = size * room / painter.width;
      painter.dispose();
      painter = _lay(
        text,
        style.copyWith(fontSize: smaller, color: color, height: 1.2).vary(width: 75),
      );
    }
    return Written(painter, Offset(x ?? box.width / 2, y));
  }

  static TextPainter _lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
}
