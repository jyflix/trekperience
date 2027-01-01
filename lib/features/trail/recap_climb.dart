import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import 'recap_scene.dart';
import 'recap_story.dart';

/// The climb after dark: the hill they walked, and a lamp going up it.
class ClimbMoment extends ConsumerWidget {
  const ClimbMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  /// The lamp is under way between these two.
  static const _sets = .08, _arrives = .72;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = story.log;
    final still = Motion.reduced(context);
    final feet = ref.feet;
    return ColoredBox(
      color: const Color(0xFF0B1730),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _ClimbPainter(story: story, play: play, still: still),
          ),
          Align(
            alignment: Alignment.topLeft,
            child: MomentWords(
              ink: Colors.white,
              children: [
                Text('On foot', style: Type.title),
                Semantics(
                  label: Format.km(log.distanceKm),
                  excludeSemantics: true,
                  child: AnimatedBuilder(
                    animation: play,
                    builder: (context, _) {
                      final t = still
                          ? 1.0
                          : stretch(play.value, _sets, _arrives, Curves.easeInOutSine);
                      return Text(
                        // Counts in whole steps, and ends on the figure itself.
                        t >= 1
                            ? Format.km(log.distanceKm)
                            : '${(log.distanceKm * t).toStringAsFixed(1)} km',
                        style: Type.figure(74, weight: 700),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${Format.altitude(log.ascentM, feet: feet)} up, in ${Format.duration(log.duration)}',
                  style: Type.title.vary(weight: 560),
                ),
                if (story.climb.isSketch)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('The line is that of the route.', style: Type.small),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClimbPainter extends CustomPainter {
  _ClimbPainter({required this.story, required this.play, required this.still})
    : super(repaint: play);

  final RecapStory story;
  final Animation<double> play;
  final bool still;

  static const _lamp = Color(0xFFFFD166);
  static final _names = <String, TextPainter>{};

  ({Size size, Path hill, PathMetric line, Rect frame, Offset top})? _shape;

  ({Size size, Path hill, PathMetric line, Rect frame, Offset top}) _shapeFor(Size size) {
    if (_shape case final shape? when shape.size == size) return shape;
    final frame = Rect.fromLTRB(
      Space.gutter,
      size.height * .52,
      size.width - Space.gutter,
      size.height * .84,
    );
    final climb = story.climb;
    final line = climb.path(frame);
    final first = climb.spot(climb.points.first, frame),
        last = climb.spot(climb.points.last, frame);
    return _shape = (
      size: size,
      frame: frame,
      top: climb.top(frame),
      line: line.computeMetrics().first,
      hill: Path()
        ..moveTo(-2, size.height)
        ..lineTo(-2, lerp(first.dy, size.height, .12))
        ..lineTo(first.dx, first.dy)
        ..extendWithPath(line, Offset.zero)
        ..lineTo(size.width + 2, lerp(last.dy, size.height, .1))
        ..lineTo(size.width + 2, size.height)
        ..close(),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(
      page,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1730), Color(0xFF26406F), Color(0xFF8A7A9A)],
          stops: [.1, .62, 1],
        ).createShader(page),
    );
    final shape = _shapeFor(size);
    final random = math.Random(11);
    final star = Paint();
    for (var i = 0; i < 90; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        math.pow(random.nextDouble(), 1.3) * size.height * .6,
      );
      canvas.drawCircle(
        at,
        .5 + random.nextDouble() * .9,
        star..color = Colors.white.withValues(alpha: .25 + random.nextDouble() * .5),
      );
    }

    final t = still
        ? 1.0
        : stretch(play.value, ClimbMoment._sets, ClimbMoment._arrives, Curves.easeInOutSine);
    canvas.drawPath(
      shape.hill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14233D), Color(0xFF070E1A)],
        ).createShader(Rect.fromLTRB(0, shape.top.dy, size.width, size.height)),
    );

    final line = shape.line;
    final gone = line.length * t;
    final walked = line.extractPath(0, gone);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        walked,
        pen
          ..strokeWidth = 11
          ..color = _lamp.withValues(alpha: .28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawPath(
        walked,
        pen
          ..strokeWidth = 3.4
          ..color = _lamp
          ..maskFilter = null,
      );

    final at = line.getTangentForOffset(gone)?.position ?? shape.top;
    if (t < 1) {
      // The lamp lights the slope around it.
      canvas
        ..drawCircle(
          at,
          64,
          Paint()
            ..shader = RadialGradient(
              colors: [_lamp.withValues(alpha: .5), _lamp.withValues(alpha: 0)],
            ).createShader(Rect.fromCircle(center: at, radius: 64)),
        )
        ..drawCircle(at, 6, Paint()..color = Colors.white);
      final km = (at.dx - shape.frame.left) / shape.frame.width * story.climb.km;
      // On the way down the name goes inside the hill, clear of the line.
      final before = line.getTangentForOffset(math.max(0, gone - 12))?.position ?? at;
      _name(canvas, size, story.placeAt(km), at, 1, isBelow: at.dy > before.dy + 1);
    } else {
      final arrived = still ? 1.0 : stretch(play.value, ClimbMoment._arrives, .82);
      canvas
        ..drawCircle(
          shape.top,
          lerp(40, 15, arrived),
          Paint()..color = _lamp.withValues(alpha: .3 * arrived),
        )
        ..drawCircle(shape.top, 7 * arrived, Paint()..color = Colors.white);
      final km = (shape.top.dx - shape.frame.left) / shape.frame.width * story.climb.km;
      _name(canvas, size, story.placeAt(km), shape.top, clamp01(arrived));
    }
  }

  void _name(
    Canvas canvas,
    Size size,
    String? name,
    Offset at,
    double alpha, {
    bool isBelow = false,
  }) {
    if (name == null || alpha < .5) return;
    if (_names.length > 60) _names.clear();
    final text = _names[name] ??= TextPainter(
      text: TextSpan(text: name, style: Type.label.tint(Colors.white)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 220);
    final left = (at.dx - text.width / 2)
        .clamp(Space.gutter, math.max(Space.gutter, size.width - Space.gutter - text.width))
        .toDouble();
    text.paint(canvas, Offset(left, isBelow ? at.dy + 26 : at.dy - 42));
  }

  @override
  bool shouldRepaint(_ClimbPainter old) => old.story != story || old.still != still;
}
