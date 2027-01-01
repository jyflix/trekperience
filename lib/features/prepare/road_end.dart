import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';

/// Where the road leads: the country of the trek, seen through the arch of a
/// milestone as wide as the page.
class RoadEnd extends StatelessWidget {
  const RoadEnd({required this.trek, required this.detail, required this.onTap, super.key});

  final Trek trek;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final light = Light.at(trek.scene.hour, trek.scene.air);
    final white = light.wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final halo = white ? const Color(0xFF071C2E) : Colors.white;
    final glow = [
      Shadow(color: halo.withValues(alpha: .6), blurRadius: 14),
      Shadow(color: halo.withValues(alpha: .4), blurRadius: 3),
    ];
    return Pressable(
      onTap: onTap,
      depth: .012,
      label: '${trek.name}, $detail. Open the trek',
      child: CustomPaint(
        painter: _LastSteps(context.palette),
        child: Padding(
          padding: const EdgeInsets.only(top: 26),
          child: SizedBox(
            height: 300,
            child: ClipPath(
              clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 0, rise: 86)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Diorama(scene: trek.scene, trekker: .3),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(44, 40, 44, 0),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Column(
                        children: [
                          Text(
                            trek.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Type.display.copyWith(color: ink, shadows: glow, fontSize: 26),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            detail,
                            textAlign: TextAlign.center,
                            style: Type.bodyStrong.copyWith(color: ink, shadows: glow),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The last dashes of the road, bending over to the top of the arch.
class _LastSteps extends CustomPainter {
  const _LastSteps(this.c);

  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Path()
      ..moveTo(46, 0)
      ..cubicTo(44, 24, size.width * .2, 14, size.width * .3, 40);
    final whole = road.computeMetrics().first;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = Color.lerp(c.line, c.inkFaint, .35)!;
    for (var d = 5.0; d < whole.length; d += 11) {
      canvas.drawPath(whole.extractPath(d, d + 4), pen);
    }
  }

  @override
  bool shouldRepaint(_LastSteps old) => old.c != c;
}
