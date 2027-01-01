import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// A trek's year as a ridge of twelve blocks: good months stand tall in the
/// sun, bad ones lie low. Another trek pushes them up and down from left to
/// right, as a hand would along piano keys. A stone under a month is a batch.
class CatalogueYear extends StatelessWidget {
  const CatalogueYear({
    required this.best,
    required this.avoid,
    required this.now,
    this.batchesIn = const {},
    super.key,
  });

  final List<int> best, avoid;

  /// The month it is.
  final int now;

  /// Month to number of batches that leave in it.
  final Map<int, int> batchesIn;

  static const _tall = 54.0;

  double _level(int month) => best.contains(month)
      ? 1
      : avoid.contains(month)
      ? 0
      : .42;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final still = Motion.reduced(context);
    return Semantics(
      label: [
        if (best.isNotEmpty) 'Good: ${Format.monthList(best)}.',
        if (avoid.isNotEmpty) 'Stay away: ${Format.monthList(avoid)}.',
        for (final MapEntry(key: month, value: count) in batchesIn.entries)
          '${Format.plural(count, 'batch', 'batches')} in ${Format.month(month)}.',
      ].join(' '),
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var month = 1; month <= 12; month++)
                Expanded(
                  child: Column(
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: _level(month)),
                        duration: still ? Duration.zero : Duration(milliseconds: 340 + month * 45),
                        curve: Motion.ascend,
                        builder: (context, level, _) => CustomPaint(
                          size: const Size(double.infinity, _tall),
                          painter: _Block(level, c, shut: avoid.contains(month)),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        Format.monthShort(month).substring(0, 1),
                        style: (month == now ? Type.smallStrong : Type.small).copyWith(
                          color: month == now ? c.ink : c.inkSoft,
                          height: 1.25,
                        ),
                      ),
                      SizedBox(
                        height: 15,
                        child: AnimatedScale(
                          scale: batchesIn.containsKey(month) ? 1 : 0,
                          duration: still ? Duration.zero : Motion.base,
                          curve: Motion.ascend,
                          child: Container(
                            width: 11,
                            height: 13,
                            decoration: BoxDecoration(
                              color: Role.organiser.cap,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                                bottom: Radius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Block extends CustomPainter {
  const _Block(this.level, this.c, {required this.shut});

  /// 1 is a good month, 0 a bad one.
  final double level;
  final Palette c;
  final bool shut;

  @override
  void paint(Canvas canvas, Size size) {
    final height = lerp(9, size.height, level);
    final block = RRect.fromRectAndCorners(
      Rect.fromLTWH(2, size.height - height, size.width - 4, height),
      topLeft: const Radius.circular(7),
      topRight: const Radius.circular(7),
      bottomLeft: const Radius.circular(2),
      bottomRight: const Radius.circular(2),
    );
    // Grey until it climbs past the middle, then the sun reaches it.
    final sun = clamp01((level - .45) / .4);
    canvas.drawRRect(block, Paint()..color = Color.lerp(c.line, c.sun, sun)!);
    if (!shut) return;
    canvas
      ..save()
      ..clipRRect(block);
    final slat = Paint()
      ..color = c.inkFaint
      ..strokeWidth = 1.2;
    for (var x = -height; x < size.width; x += 5) {
      canvas.drawLine(Offset(x, size.height), Offset(x + height, size.height - height), slat);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Block old) => old.level != level || old.shut != shut || old.c != c;
}
