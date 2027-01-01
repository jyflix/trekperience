import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// A strip of night, in the day as well: what there is to see once the lamps are
/// out.
class NightSkyTile extends StatelessWidget {
  const NightSkyTile({required this.onTap, this.over, super.key});

  /// The trek the stars stand over.
  final String? over;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detail = over == null ? 'What stands over you after dark' : 'The stars over $over';
    return Pressable(
      onTap: onTap,
      depth: .022,
      label: 'Night sky. $detail',
      focusRadius: Corners.cardAll,
      child: ClipRRect(
        borderRadius: Corners.cardAll,
        child: CustomPaint(
          painter: const _StripPainter(),
          child: Container(
            constraints: const BoxConstraints(minHeight: 82),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Night sky', style: Type.title.tint(Colors.white)),
                const SizedBox(height: 2),
                Text(detail, style: Type.small.tint(const Color(0xFFD5DDF0))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(
      page,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF101D3F), Color(0xFF34477F)],
        ).createShader(page),
    );
    final random = math.Random(5);
    final star = Paint();
    for (var i = 0; i < 46; i++) {
      // Most of them to the right, clear of the words.
      final x = (1 - math.pow(random.nextDouble(), 1.9)) * size.width;
      canvas.drawCircle(
        Offset(x, random.nextDouble() * size.height * .8),
        .5 + random.nextDouble() * (i % 9 == 0 ? 1.5 : .7),
        star..color = Colors.white.withValues(alpha: .35 + random.nextDouble() * .6),
      );
    }
    final ridge = Path()..moveTo(0, size.height);
    const heights = [.2, .12, .24, .13, .3, .2, .4, .26, .33, .18, .25, .12];
    for (final (i, high) in heights.indexed) {
      ridge.lineTo(size.width * i / (heights.length - 1), size.height - 42 * high);
    }
    canvas.drawPath(
      ridge
        ..lineTo(size.width, size.height)
        ..close(),
      Paint()..color = const Color(0xFF0A1226),
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) => false;
}
