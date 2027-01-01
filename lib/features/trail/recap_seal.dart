import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'recap_scene.dart';
import 'recap_story.dart';

/// The seal comes down on the page. A simulated walk leaves only the outline.
class SealMoment extends ConsumerStatefulWidget {
  const SealMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  @override
  ConsumerState<SealMoment> createState() => _SealMomentState();
}

class _SealMomentState extends ConsumerState<SealMoment> {
  bool _struck = false;

  /// The blow, as a share of the moment.
  static const _strike = .2;

  @override
  void initState() {
    super.initState();
    widget.play.addListener(_listen);
  }

  void _listen() {
    if (_struck || widget.play.value < _strike) return;
    _struck = true;
    if (!widget.story.log.simulated) Haptics.strike();
  }

  @override
  void dispose() {
    widget.play.removeListener(_listen);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final story = widget.story;
    final simulated = story.log.simulated;
    final still = Motion.reduced(context);
    final size = MediaQuery.sizeOf(context);
    final isShort = size.height < 700;
    final earned = story.earned.take(3).toList();
    final seal = math.min(size.width * .72, size.height * (earned.isEmpty ? .38 : .33));
    return ColoredBox(
      color: c.surface,
      child: Column(
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: MomentWords(
              ink: c.ink,
              children: [
                Semantics(
                  header: true,
                  child: Text(simulated ? 'Your stamp goes here' : 'You did it', style: Type.hero),
                ),
                const SizedBox(height: 8),
                Text(
                  simulated
                      ? 'This walk was simulated, so the place stays open until you have been there.'
                      : 'The stamp of ${story.name} is in your passport.',
                  style: Type.heading.vary(weight: 520),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox.square(
                  dimension: seal,
                  child: AnimatedBuilder(
                    animation: widget.play,
                    builder: (context, child) {
                      final t = still ? 1.0 : widget.play.value;
                      if (simulated) {
                        return Opacity(opacity: stretch(t, .06, .3, Curves.easeOut), child: child);
                      }
                      // Falls faster and faster, and rebounds a hair.
                      final fall = clamp01((t - .1) / (_strike - .1));
                      final after = math.max(0.0, t - _strike) * 6.4;
                      final give = still ? 0.0 : .035 * math.sin(after * 30) * math.exp(-after * 9);
                      return Opacity(
                        opacity: clamp01(fall * 3),
                        child: Transform.scale(
                          scale: lerp(2.5, 1, fall * fall * fall) + give,
                          child: child,
                        ),
                      );
                    },
                    child: CustomPaint(
                      painter: SealPainter(
                        story: story,
                        ink: simulated
                            ? c.inkFaint
                            : c.night
                            ? const Color(0xFF9DB0F2)
                            : const Color(0xFF2B3F8C),
                        height: ref.altitude(story.log.maxAltitudeM),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (earned.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, isShort ? 20 : 48),
              child: AnimatedBuilder(
                animation: widget.play,
                builder: (context, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, milestone) in earned.indexed)
                      Flexible(
                        child: _Earned(
                          milestone,
                          t: still ? 1 : stretch(widget.play.value, .34 + i * .08, .48 + i * .08),
                          width: isShort ? 54 : 70,
                        ),
                      ),
                  ],
                ),
              ),
            )
          else
            SizedBox(height: isShort ? 24 : 72),
        ],
      ),
    );
  }
}

/// A milestone this walk brought, rising out of the ground.
class _Earned extends StatelessWidget {
  const _Earned(this.milestone, {required this.t, required this.width});

  final Milestone milestone;
  final double t, width;

  /// The same five that mark roles.
  static Color _cap(MilestoneCap cap) => switch (cap) {
    MilestoneCap.orange => Role.explorer,
    MilestoneCap.yellow => Role.member,
    MilestoneCap.green => Role.leader,
    MilestoneCap.blue => Role.organiser,
    MilestoneCap.black => Role.admin,
  }.cap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: clamp01(t),
            child: RoadStone(
              cap: _cap(milestone.cap),
              width: width,
              seed: milestone.id.length,
              child: const Icon(Icons.check_rounded, size: 34, color: StonePaint.ink),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Opacity(
          opacity: clamp01(t),
          child: Text(
            milestone.title,
            maxLines: 2,
            textAlign: TextAlign.center,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
            style: Type.smallStrong.ink(context),
          ),
        ),
      ],
    ),
  );
}

/// A round seal with their own climb in the middle. Drawn in one ink.
class SealPainter extends CustomPainter {
  SealPainter({required this.story, required this.ink, required this.height});

  final RecapStory story;
  final Color ink;

  /// How high they stood, in words.
  final String height;

  @override
  void paint(Canvas canvas, Size size) {
    final simulated = story.log.simulated;
    canvas
      ..save()
      ..scale(size.width / 200)
      ..translate(100, 100)
      ..rotate(simulated ? 0 : -.09)
      ..translate(-100, -100);
    const centre = Offset(100, 100);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = ink;
    if (simulated) {
      for (final (radius, width) in const [(94.0, 3.0), (71.0, 1.6)]) {
        final dashes = (radius * .42).round();
        for (var i = 0; i < dashes; i++) {
          canvas.drawArc(
            Rect.fromCircle(center: centre, radius: radius),
            i * 2 * math.pi / dashes,
            math.pi / dashes,
            false,
            line..strokeWidth = width,
          );
        }
      }
    } else {
      canvas
        ..saveLayer(const Rect.fromLTWH(-4, -4, 208, 208), Paint())
        ..drawCircle(centre, 94, line..strokeWidth = 4.6)
        ..drawCircle(centre, 71, line..strokeWidth = 1.8);
    }

    _round(canvas, story.name, 78.5, ink, isUpper: true);
    _round(
      canvas,
      simulated ? 'Simulated' : Format.date(story.log.startedAt),
      78.5,
      ink,
      isUpper: false,
    );
    for (final side in const [-1, 1]) {
      canvas.drawCircle(centre + Offset(82.5 * side, 0), 2.6, Paint()..color = ink);
    }

    // Their climb, as a hill across the middle.
    const frame = Rect.fromLTRB(28, 62, 172, 112);
    final climb = story.climb.path(frame);
    final hill = Path.from(climb)
      ..lineTo(182, 124)
      ..lineTo(182, 190)
      ..lineTo(18, 190)
      ..lineTo(18, 124)
      ..close();
    canvas
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: centre, radius: 66)));
    if (simulated) {
      canvas.drawPath(climb, line..strokeWidth = 2);
    } else {
      canvas.drawPath(hill, Paint()..color = ink);
    }
    canvas.restore();
    final words = TextPainter(
      text: TextSpan(
        text: height,
        style: Type.figure(29, weight: 720, width: 84).tint(simulated ? ink : Colors.black),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (simulated) {
      words.paint(canvas, Offset(100 - words.width / 2, 126));
    } else {
      // Cut out of the rubber.
      canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstOut);
      words.paint(canvas, Offset(100 - words.width / 2, 126));
      _wear(canvas);
      canvas
        ..restore()
        ..restore();
    }
    words.dispose();
    canvas.restore();
  }

  /// Where the rubber did not quite touch the paper.
  void _wear(Canvas canvas) {
    final random = math.Random(story.log.startedAt.day * 31 + story.log.startedAt.month);
    final gone = Paint();
    for (var i = 0; i < 150; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble() * 200, random.nextDouble() * 200),
        .4 + random.nextDouble() * 1.1,
        gone..color = Colors.black.withValues(alpha: .3 + random.nextDouble() * .5),
      );
    }
  }

  /// Letters along the ring, upright at the top and at the bottom.
  void _round(Canvas canvas, String words, double radius, Color color, {required bool isUpper}) {
    final style = Type.figure(15.5, weight: 700, width: 104).tint(color);
    final letters = [
      for (final letter in words.characters)
        TextPainter(
          text: TextSpan(text: letter, style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    const gap = 1.5;
    final long = letters.fold(0.0, (sum, l) => sum + l.width + gap) - gap;
    // A long name closes up rather than biting its tail.
    final squeeze = math.min(1.0, radius * 2.55 / long);
    final way = isUpper ? 1 : -1;
    var angle = -way * long * squeeze / radius / 2;
    for (final letter in letters) {
      final half = letter.width * squeeze / radius / 2;
      angle += way * half;
      canvas
        ..save()
        ..translate(100, 100)
        ..rotate(angle)
        ..translate(0, isUpper ? -radius - 4 : radius + 4)
        ..scale(squeeze, 1);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
      canvas.restore();
      angle += way * (half + gap * squeeze / radius);
      letter.dispose();
    }
  }

  @override
  bool shouldRepaint(SealPainter old) =>
      old.story != story || old.ink != ink || old.height != height;
}
