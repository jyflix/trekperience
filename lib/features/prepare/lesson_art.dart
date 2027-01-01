import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import 'lesson_art_body.dart';
import 'lesson_art_land.dart';

/// A small drawing that moves to show what a card says.
@immutable
class LessonArt {
  const LessonArt(this.paint, {required this.seconds, required this.still});

  /// Paints moment [t], in seconds, on a sheet of [ArtPen.sheet].
  final void Function(ArtPen pen, double t) paint;

  /// How long it takes until it begins again.
  final double seconds;

  /// The moment that explains most by itself, for people who want no motion.
  final double still;

  static const _all = <(String, int), LessonArt>{
    ('altitude-sickness', 1): LessonArt(paintSleepingHeights, seconds: 9, still: 7.9),
    ('altitude-sickness', 2): LessonArt(paintTurnBack, seconds: 9, still: 4),
    ('layering', 0): LessonArt(paintLayers, seconds: 6, still: 1.3),
    ('packing-a-rucksack', 0): LessonArt(paintLoading, seconds: 8, still: 7),
    ('crossing-a-river', 0): LessonArt(paintRiverDay, seconds: 8, still: 6),
    ('crossing-a-river', 2): LessonArt(paintCrossing, seconds: 6, still: 1),
    ('walking-on-snow', 0): LessonArt(paintHeel, seconds: 3.2, still: 1.5),
    ('walking-on-snow', 3): LessonArt(paintGlare, seconds: 4, still: 2),
    ('monsoon-trails', 0): LessonArt(paintWarnings, seconds: 7.5, still: 7),
    ('leave-no-trace', 1): LessonArt(paintPaces, seconds: 8, still: 7),
    ('reading-the-mountain-sky', 0): LessonArt(paintStorm, seconds: 9, still: 7),
    ('reading-the-mountain-sky', 1): LessonArt(paintLens, seconds: 6, still: 2),
  };

  /// The drawing for a card, where one helps.
  static LessonArt? of(String lessonId, int card) => _all[(lessonId, card)];
}

/// What the drawings are made with: a sheet of fixed size, the daylight, the
/// page's own colours and a way to write.
class ArtPen {
  ArtPen(this.canvas, this.c, this.scale);

  static const sheet = Size(320, 190);

  final Canvas canvas;
  final Palette c;

  /// Screen units to one unit of the sheet.
  final double scale;

  static final light = Light.at(10);

  /// The ground things stand on.
  Color get earth => c.night ? const Color(0xFF2C4150) : const Color(0xFFDDE5E9);
  Color get snow => c.night ? const Color(0xFF8FA6B8) : const Color(0xFFD2E0EA);

  Paint fill(Color color) => Paint()..color = color;

  Paint line(Color color, double width) => Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  static final _written = <(String, Color, int), TextPainter>{};

  /// Writes [text] with the middle of its first line's top at [at]. Letters
  /// keep a size that can be read, however small the sheet.
  void write(
    String text,
    Offset at, {
    Color? color,
    bool strong = false,
    Alignment align = Alignment.topCenter,
    double alpha = 1,
  }) {
    if (alpha <= 0) return;
    final ink = (color ?? (strong ? c.ink : c.inkSoft)).withValues(alpha: alpha);
    final size = ((strong ? 13 : 12) / math.max(.7, scale) * 10).round();
    if (_written.length > 240) {
      for (final old in _written.values) {
        old.dispose();
      }
      _written.clear();
    }
    final words = _written.putIfAbsent(
      (text, ink, size),
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: Type.caption
              .vary(weight: strong ? 700 : 560)
              .copyWith(color: ink, fontSize: size / 10, height: 1.15),
        ),
        textAlign: align.x < 0
            ? TextAlign.left
            : align.x > 0
            ? TextAlign.right
            : TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    words.paint(
      canvas,
      at - Offset(words.width * (align.x + 1) / 2, words.height * (align.y + 1) / 2),
    );
  }
}

/// Shows a [LessonArt] and lets it run while [alive].
class LessonArtView extends StatefulWidget {
  const LessonArtView(this.art, {this.alive = true, super.key});

  final LessonArt art;
  final bool alive;

  @override
  State<LessonArtView> createState() => _LessonArtViewState();
}

class _LessonArtViewState extends State<LessonArtView> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(
    (now) => _time.value = now.inMicroseconds / 1e6 % widget.art.seconds,
  );

  void _sync() {
    final still = Motion.reduced(context);
    final run = widget.alive && !still;
    if (run && !_ticker.isActive) _ticker.start();
    if (!run) _ticker.stop();
    if (still) _time.value = widget.art.still;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LessonArtView old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AspectRatio(
        aspectRatio: ArtPen.sheet.aspectRatio,
        child: CustomPaint(painter: _ArtPainter(widget.art, _time, context.palette)),
      ),
    ),
  );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.time, this.c) : super(repaint: time);

  final LessonArt art;
  final ValueNotifier<double> time;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / ArtPen.sheet.width;
    canvas
      ..save()
      ..scale(scale)
      ..clipRect(Offset.zero & ArtPen.sheet);
    art.paint(ArtPen(canvas, c, scale), time.value);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art || old.c != c;
}
