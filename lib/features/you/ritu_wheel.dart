import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The Indian year as a wheel of six seasons. The sun goes round to today, and
/// every season you have finished a trek in takes its colour as it passes.
class RituWheel extends StatelessWidget {
  const RituWheel({required this.walked, required this.today, super.key});

  final Set<Ritu> walked;
  final DateTime today;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wheel = ExcludeSemantics(
        child: Reveal(
          duration: const Duration(milliseconds: 2000),
          builder: (context, t) => RepaintBoundary(
            child: SizedBox.square(
              dimension: 168,
              child: CustomPaint(
                painter: _WheelPainter(
                  walked: walked,
                  now: _share(today) + 1,
                  t: t,
                  empty: context.palette.sunken,
                  ink: context.palette.ink,
                  ground: context.palette.ground,
                  sun: context.palette.sun,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${walked.length} of ${Ritu.values.length}',
                        textScaler: TextScaler.noScaling,
                        style: Type.figure(25).ink(context),
                      ),
                      Text(
                        'ritus',
                        textScaler: TextScaler.noScaling,
                        style: Type.small.soft(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final names = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final ritu in Ritu.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _Season(ritu: ritu, isWalked: walked.contains(ritu)),
            ),
        ],
      );
      final isNarrow = box.maxWidth < 168 + 22 + MediaQuery.textScalerOf(context).scale(138);
      return isNarrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [wheel, const SizedBox(height: 16), names],
            )
          : Row(
              children: [
                wheel,
                const SizedBox(width: 22),
                Expanded(child: names),
              ],
            );
    },
  );

  /// Where a day sits in the year, 0 on 1 January.
  static double _share(DateTime day) => day.difference(DateTime(day.year)).inHours / 24 / 365.25;
}

class _Season extends StatelessWidget {
  const _Season({required this.ritu, required this.isWalked});

  final Ritu ritu;
  final bool isWalked;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '${ritu.label}, ${ritu.english}, ${ritu.months.map(Format.month).join(' and ')}, '
        '${isWalked ? 'walked' : 'not yet'}',
    excludeSemantics: true,
    child: Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isWalked ? ritu.paint : null,
            border: isWalked ? null : Border.all(color: context.palette.inkFaint, width: 1.4),
          ),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: ritu.label,
              style: isWalked ? Type.label.ink(context) : Type.label.soft(context),
              children: [
                TextSpan(
                  text: '  ${ritu.months.map(Format.monthShort).join(', ')}',
                  style: Type.small.soft(context),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

extension RituPaint on Ritu {
  /// Something you would see then: rhododendrons, mangoes, wet rice, a washed
  /// sky, dry grass, ice.
  Color get paint => switch (this) {
    Ritu.vasant => const Color(0xFFD34A6C),
    Ritu.grishma => const Color(0xFFEFA02B),
    Ritu.varsha => const Color(0xFF2E8F6B),
    Ritu.sharad => const Color(0xFF4A8FD3),
    Ritu.hemant => const Color(0xFFB2703A),
    Ritu.shishir => const Color(0xFF8FB4CC),
  };
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter({
    required this.walked,
    required this.now,
    required this.t,
    required this.empty,
    required this.ink,
    required this.ground,
    required this.sun,
  });

  final Set<Ritu> walked;

  /// Turns the sun makes from 1 January until it rests on today. More than one,
  /// so that it passes every season.
  final double now;
  final double t;
  final Color empty, ink, ground, sun;

  static const _thick = 27.0;

  /// January is at the top, and the year runs clockwise.
  static double _angle(double year) => -math.pi / 2 + year * 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final ring = Rect.fromCircle(center: centre, radius: size.width / 2 - 13 - _thick / 2);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _thick;
    final sunAt = now * t;
    const gap = .035;
    for (final ritu in Ritu.values) {
      // January and February open the year, though Shishir closes the cycle.
      final from = (ritu.months.first - 1) / 12;
      const span = 1 / 6;
      canvas.drawArc(
        ring,
        _angle(from) + gap,
        span * 2 * math.pi - gap * 2,
        false,
        arc..color = empty,
      );
      if (walked.contains(ritu)) {
        final filled = clamp01((sunAt - from) / span);
        if (filled > 0) {
          canvas.drawArc(
            ring,
            _angle(from) + gap,
            (span * 2 * math.pi - gap * 2) * filled,
            false,
            arc..color = ritu.paint,
          );
        }
      }
      final word = TextPainter(
        text: TextSpan(
          text: ritu.devanagari,
          style: Type.hindi(
            12.5,
            weight: 620,
          ).copyWith(color: walked.contains(ritu) ? Colors.white : ink.withValues(alpha: .62)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _onArc(canvas, word, centre, ring.width / 2, _angle(from + span / 2));
      word.dispose();
    }

    final a = _angle(sunAt);
    final at = centre + Offset(math.cos(a), math.sin(a)) * (size.width / 2 - 9);
    canvas
      ..drawCircle(at, 9.5, Paint()..color = ground)
      ..drawCircle(at, 6.5, Paint()..color = sun);
  }

  /// Sets a word on the ring. Below the middle it is turned, so that nobody has
  /// to read upside down.
  static void _onArc(Canvas canvas, TextPainter word, Offset centre, double radius, double angle) {
    final isLow = math.sin(angle) > .1;
    canvas
      ..save()
      ..translate(centre.dx + math.cos(angle) * radius, centre.dy + math.sin(angle) * radius)
      ..rotate(angle + math.pi / 2 + (isLow ? math.pi : 0));
    word.paint(canvas, Offset(-word.width / 2, -word.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.t != t ||
      old.now != now ||
      old.walked.length != walked.length ||
      old.empty != empty ||
      old.ink != ink;
}
