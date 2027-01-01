import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show PointMode;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/theme/type.dart';
import '../core/util/format.dart';
import '../domain/domain.dart';
import 'passport_paper.dart';
import 'stamp_style.dart';
import 'units.dart';

/// The print a trek leaves in the passport, ready to draw.
///
/// One colour of ink on whatever paper is below. The hill is the trek's own
/// height line, and the numbers inside it are cut out, the way a real rubber
/// stamp is carved. Laying out text costs more than drawing it, so keep an art
/// for as long as its stamp is in sight and [dispose] it after.
class StampArt {
  StampArt(this.trek, this.date, {this.times = 1, this.feet = false})
    : style = StampStyle.of(trek) {
    final bounds = style.outline.getBounds();
    _top = bounds.top;
    _tall = bounds.height;
    final ink = Paint()..color = style.ink, room = style.room;
    _name = _fitted(trek.name, ink, room.name);
    _isTwoLines = _name.computeLineMetrics().length > 1;
    _hindi = _line(
      trek.devanagari,
      Type.hindi(_isTwoLines ? 13 : 15, weight: 620),
      ink,
      room.name * .8,
    );
    _height = _line(
      Format.altitude(trek.high.altitudeM, feet: feet),
      Type.figure(27, weight: 720, width: 84),
      _carved,
      140,
    );
    _state = _line(
      trek.state,
      Type.caption.vary(weight: 640, width: 88).copyWith(fontSize: 11.5),
      _carved,
      room.state,
    );
    _date = _line(
      times > 1 ? '${Format.date(date)}  ×$times' : Format.date(date),
      Type.figure(13.5, weight: 680, width: 92),
      _carved,
      room.date,
    );
    _hill = _hillOf(trek);
    _specks = [
      for (final (i, share) in const [(0, 90), (1, 70), (2, 26)]) _scatter(style.seed + i, share),
    ];
  }

  final Trek trek;
  final DateTime date;
  final int times;
  final bool feet;
  final StampStyle style;

  late final double _top, _tall;
  late final bool _isTwoLines;
  late final TextPainter _name, _hindi, _height, _state, _date;
  late final Path _hill;
  late final List<Float32List> _specks;

  static final _whole = (Offset.zero & StampStyle.box).inflate(6);

  /// For letters that are cut out of the ink, not printed on it.
  static final _carved = Paint()..blendMode = BlendMode.dstOut;

  /// Draws into a [StampStyle.box], upright. [wet] is 1 the moment it is
  /// struck: heavy and full, and it dries to 0.
  void paint(Canvas canvas, {double wet = 0}) {
    final outline = style.outline;
    final ink = Color.lerp(style.ink, Colors.black, wet * .28)!;
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    if (wet > 0) {
      // Ink creeps into the paper around the edge.
      canvas.drawPath(
        outline,
        Paint()
          ..color = ink.withValues(alpha: .30 * wet)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas
      ..saveLayer(_whole, Paint()..color = Colors.black.withValues(alpha: lerp(.88, 1, wet)))
      ..drawPath(outline, line..strokeWidth = 4.4)
      ..drawPath(style.inner, line..strokeWidth = 1.5);

    final rows = style.room.rows;
    _center(canvas, _hindi, rows[0] - (_isTwoLines ? .04 : 0));
    _center(canvas, _name, rows[1]);
    canvas
      ..save()
      ..clipPath(style.window)
      ..translate(0, _top)
      ..scale(1, _tall / 200)
      ..drawPath(_hill, Paint()..color = ink)
      ..restore();
    _center(canvas, _height, rows[2]);
    _center(canvas, _state, rows[3]);
    _center(canvas, _date, rows[4]);

    _wear(canvas, 1 - wet * .85);
    canvas.restore();
  }

  void _center(Canvas canvas, TextPainter text, double at) =>
      text.paint(canvas, Offset(100 - text.width / 2, _top + _tall * at - text.height / 2));

  /// Where the rubber did not quite touch the paper.
  void _wear(Canvas canvas, double amount) {
    if (amount <= 0) return;
    final gone = Paint()
      ..blendMode = BlendMode.dstOut
      ..strokeCap = StrokeCap.round;
    for (final (i, width) in const [1.1, 2.0, 3.6].indexed) {
      canvas.drawRawPoints(
        ui.PointMode.points,
        _specks[i],
        gone
          ..strokeWidth = width
          ..color = Colors.black.withValues(alpha: const [.75, .5, .34][i] * amount),
      );
    }
    // Pressed harder on one side than on the other.
    final a = style.seed % 360 / 180 * math.pi;
    final lean = Alignment(math.cos(a), math.sin(a));
    canvas.drawRect(
      _whole,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = LinearGradient(
          begin: lean,
          end: -lean,
          colors: [
            Colors.black.withValues(alpha: 0),
            Colors.black.withValues(alpha: .04 * amount),
            Colors.black.withValues(alpha: .46 * amount),
          ],
          stops: const [0, .55, 1],
        ).createShader(_whole),
    );
  }

  void dispose() {
    for (final text in [_name, _hindi, _height, _state, _date]) {
      text.dispose();
    }
  }

  static TextPainter _line(String text, TextStyle style, Paint pen, double width) {
    final painter = _lay(text, style, pen, double.infinity, 1);
    if (painter.width <= width) return painter;
    final size = style.fontSize! * width / painter.width;
    painter.dispose();
    return _lay(text, style.copyWith(fontSize: size), pen, double.infinity, 1);
  }

  /// The name, as large as it goes: narrower first, then on two lines.
  static TextPainter _fitted(String name, Paint pen, double room) {
    const steps = [
      (27.0, 100.0, 1),
      (25.0, 86.0, 1),
      (22.5, 78.0, 1),
      (20.0, 76.0, 1),
      (20.0, 88.0, 2),
      (17.0, 76.0, 2),
    ];
    for (final (size, width, lines) in steps) {
      final painter = _lay(
        name,
        Type.title.vary(weight: 740, width: width).copyWith(fontSize: size, height: 1),
        pen,
        lines == 1 ? double.infinity : room,
        lines,
      );
      final fits = !painter.didExceedMaxLines && painter.width <= room;
      if (fits || (size, width, lines) == steps.last) return painter;
      painter.dispose();
    }
    throw StateError('unreachable');
  }

  static TextPainter _lay(String text, TextStyle style, Paint pen, double width, int lines) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(foreground: pen),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: lines,
      )..layout(maxWidth: width);

  /// The height line of the trek as a solid hill, in a 200 by 200 box.
  static Path _hillOf(Trek trek) {
    const crest = 97.0, foot = 126.0;
    final km = trek.routeKm;
    final heights = [for (var i = 0; i <= 64; i++) trek.altitudeAt(km * i / 64)];
    final low = heights.reduce(math.min), high = heights.reduce(math.max);
    final span = math.max(1, high - low);
    final path = Path()..moveTo(0, 210);
    for (final (i, height) in heights.indexed) {
      path.lineTo(200 * i / 64, lerp(foot, crest, clamp01((height - low) / span)));
    }
    return path
      ..lineTo(200, 210)
      ..close();
  }

  static Float32List _scatter(int seed, int count) {
    final random = math.Random(seed);
    return Float32List.fromList([for (var i = 0; i < count * 2; i++) random.nextDouble() * 200]);
  }
}

/// A stamp on its own, tilted the way it was struck.
class StampMark extends ConsumerStatefulWidget {
  const StampMark({
    required this.trek,
    required this.date,
    this.times = 1,
    this.size = 150,
    super.key,
  });

  final Trek trek;
  final DateTime date;
  final int times;
  final double size;

  @override
  ConsumerState<StampMark> createState() => _StampMarkState();
}

class _StampMarkState extends ConsumerState<StampMark> {
  StampArt? _art;

  StampArt _of(bool feet) {
    final old = _art;
    if (old != null &&
        old.trek == widget.trek &&
        old.date == widget.date &&
        old.times == widget.times &&
        old.feet == feet) {
      return old;
    }
    old?.dispose();
    return _art = StampArt(widget.trek, widget.date, times: widget.times, feet: feet);
  }

  @override
  void dispose() {
    _art?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feet = ref.feet;
    return Semantics(
      image: true,
      label:
          'Stamp: ${widget.trek.name}, ${Format.altitude(widget.trek.high.altitudeM, feet: feet)}, '
          '${widget.trek.state}, ${Format.date(widget.date)}',
      child: RepaintBoundary(
        child: CustomPaint(size: Size.square(widget.size), painter: _MarkPainter(_of(feet))),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.art);

  final StampArt art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(art.style.tilt)
      ..scale(size.width / StampStyle.box.width)
      ..translate(-100, -100);
    art.paint(canvas);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.art != art;
}

/// A stamp on a scrap of passport paper, for lists. Ink needs paper: on a dark
/// page it would not show.
class StampTile extends StatelessWidget {
  const StampTile({required this.trek, required this.date, this.size = 54, super.key});

  final Trek trek;
  final DateTime date;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: BookPaint.paper,
      borderRadius: BorderRadius.circular(size * .2),
    ),
    child: StampMark(trek: trek, date: date, size: size * .88),
  );
}

/// Where a stamp is about to go: its outline, drawn lightly in pencil.
class StampPlace extends StatelessWidget {
  const StampPlace({required this.trek, this.size = 150, super.key});

  final Trek trek;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _PlacePainter(StampStyle.of(trek)),
      child: Center(
        child: SizedBox(
          width: size * .52,
          child: Text(
            '${trek.name}, ready to stamp',
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: Type.caption
                .copyWith(fontSize: size * .086, color: BookPaint.inkSoft)
                .vary(weight: 640),
          ),
        ),
      ),
    ),
  );
}

class _PlacePainter extends CustomPainter {
  const _PlacePainter(this.style);

  final StampStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(style.tilt)
      ..scale(size.width / StampStyle.box.width)
      ..translate(-100, -100);
    pencilStamp(canvas, style);
  }

  @override
  bool shouldRepaint(_PlacePainter old) => old.style.shape != style.shape;
}

/// The outline of a stamp in pencil, in the same box as [StampArt.paint].
void pencilStamp(Canvas canvas, StampStyle style) => pencilAround(canvas, style.outline);

/// Goes round [path] with a light dashed pencil line.
void pencilAround(Canvas canvas, Path path, {double width = 2.2}) {
  final pencil = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width
    ..color = BookPaint.inkSoft.withValues(alpha: .6);
  for (final line in path.computeMetrics()) {
    final dashes = (line.length / 13).round();
    for (var i = 0; i < dashes; i++) {
      final from = line.length * i / dashes;
      canvas.drawPath(line.extractPath(from, from + 6.5), pencil);
    }
  }
}
