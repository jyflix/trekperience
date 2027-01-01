import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import 'recap_scene.dart';
import 'recap_story.dart';

/// How high they stood, among treks whose names they know. The peaks are true
/// to scale with each other.
class HeightMoment extends ConsumerWidget {
  const HeightMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final still = Motion.reduced(context);
    final feet = ref.feet;
    final mine = story.log.maxAltitudeM;
    final next = story.above;
    final lines = [
      if (story.below.lastOrNull case final peak?)
        'Higher than ${peak.name} goes, by ${Format.altitude(mine - peak.altitudeM, feet: feet)}.',
      if (next != null)
        '${next.name} goes ${Format.altitude(next.altitudeM - mine, feet: feet)} higher.'
      else
        'No other trek here goes higher.',
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _LadderPainter(
            peaks: [...story.below, ?next],
            mine: mine,
            play: play,
            still: still,
            feet: feet,
          ),
        ),
        Align(
          alignment: Alignment.topLeft,
          child: MomentWords(
            ink: const Color(0xFF0E1D26),
            children: [
              Text(
                story.log.simulated ? 'The top of this walk' : 'You stood at',
                style: Type.title,
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(Format.altitude(mine, feet: feet), style: Type.figure(74, weight: 700)),
              ),
              const SizedBox(height: 6),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(line, style: Type.heading),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LadderPainter extends CustomPainter {
  _LadderPainter({
    required this.peaks,
    required this.mine,
    required this.play,
    required this.still,
    required this.feet,
  }) : super(repaint: play);

  final List<Peak> peaks;
  final int mine;
  final Animation<double> play;
  final bool still, feet;

  static const _ink = Color(0xFF0E1D26), _sun = Color(0xFFFFC426);

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(
      page,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9CCBEA), Color(0xFFD9EBF3), Color(0xFFFBE9C8)],
        ).createShader(page),
    );
    final t = still ? 1.0 : play.value;
    final isShort = size.height < 700;
    final foot = size.height - (isShort ? 74 : 104);
    final crest = size.height * (isShort ? .56 : .46);
    final high = [mine, ...peaks.map((p) => p.altitudeM)].reduce(math.max);
    double y(num altitude) => lerp(foot, crest, altitude / high);

    final count = peaks.length;
    final slot = (size.width - Space.gutter * 2) / math.max(1, count);
    // The highest stand at the back.
    for (final (i, peak) in peaks.indexed.toList().reversed) {
      final grown = still ? 1.0 : stretch(t, .04 + i * .05, .3 + i * .05);
      if (grown <= 0) continue;
      final x = Space.gutter + slot * (i + .5);
      final top = lerp(foot, y(peak.altitudeM), grown);
      // Broad enough to lean on each other, as a range does.
      final wide = math.min(slot * 1.9, (foot - y(peak.altitudeM)) * 1.1 + 30);
      _peak(canvas, Offset(x, top), foot, wide, peak.altitudeM < mine);
    }
    canvas.drawRect(Rect.fromLTRB(0, foot, size.width, size.height), Paint()..color = _ink);
    for (final (i, peak) in peaks.indexed) {
      final x = Space.gutter + slot * (i + .5);
      _write(
        canvas,
        Format.altitude(peak.altitudeM, feet: feet),
        Offset(x, foot + 9),
        slot - 4,
        Type.figure(16, weight: 700).tint(Colors.white),
        1,
      );
      _write(
        canvas,
        peak.name,
        Offset(x, foot + 29),
        slot - 6,
        Type.caption.tint(const Color(0xFFC3CFD8)),
        2,
      );
    }

    // Their own height, ruled across all of them.
    final drawn = still ? 1.0 : stretch(t, .34, .62, Motion.cross);
    if (drawn <= 0) return;
    final level = y(mine);
    final end = size.width * drawn;
    canvas
      ..drawLine(
        Offset(0, level),
        Offset(end, level),
        Paint()
          ..color = _ink
          ..strokeWidth = 5,
      )
      ..drawLine(
        Offset(0, level),
        Offset(end, level),
        Paint()
          ..color = _sun
          ..strokeWidth = 2.6,
      );
    final said = still ? 1.0 : stretch(t, .56, .68);
    if (said <= 0) return;
    final you = TextPainter(
      text: TextSpan(text: 'You', style: Type.smallStrong.tint(const Color(0xFF1C1500))),
      textDirection: TextDirection.ltr,
    )..layout();
    final tag = Rect.fromLTWH(Space.gutter, level - 13, you.width + 20, 26);
    canvas
      ..save()
      ..translate(tag.left, tag.center.dy)
      ..scale(said)
      ..translate(-tag.left, -tag.center.dy)
      ..drawRRect(RRect.fromRectAndRadius(tag, const Radius.circular(13)), Paint()..color = _sun);
    you.paint(canvas, Offset(tag.left + 10, tag.center.dy - you.height / 2));
    canvas.restore();
    you.dispose();
  }

  void _peak(Canvas canvas, Offset top, double foot, double wide, bool isPassed) {
    final a = Offset(top.dx - wide / 2, foot), b = Offset(top.dx + wide / 2, foot);
    final tall = foot - top.dy;
    final lit = isPassed ? const Color(0xFF7FA08C) : const Color(0xFF8E9DB0);
    final shade = isPassed ? const Color(0xFF5B7E6C) : const Color(0xFF6C7C92);
    canvas
      ..drawPath(Path()..addPolygon([top, a, b], true), Paint()..color = lit)
      ..drawPath(
        Path()..addPolygon([
          top,
          top + Offset(wide * .06, tall * .3),
          top + Offset(-wide * .05, tall * .58),
          Offset(top.dx + wide * .08, foot),
          b,
        ], true),
        Paint()..color = shade,
      );
  }

  void _write(Canvas canvas, String text, Offset top, double width, TextStyle style, int lines) {
    final room = math.max(20.0, width);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: SnugText.styleFor(text, style, room: room, lines: lines),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: room);
    painter
      ..paint(canvas, top - Offset(painter.width / 2, 0))
      ..dispose();
  }

  @override
  bool shouldRepaint(_LadderPainter old) =>
      old.mine != mine || old.still != still || old.feet != feet || old.peaks != peaks;
}
