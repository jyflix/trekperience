import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import 'gear_art.dart';
import 'rucksack_motion.dart';

/// What is in the air between the list and the bag, over everything else.
class FlightPainter extends CustomPainter {
  FlightPainter(this.motion, {required this.landing}) : super(repaint: motion);

  final RucksackMotion motion;

  /// Where a thing leaves the air, and how big it is by then. Asked every
  /// frame, because the page may be scrolling.
  final Rect? Function(BagFlight flight) landing;

  @override
  void paint(Canvas canvas, Size size) {
    for (final flight in motion.flights) {
      final to = landing(flight);
      if (to == null) continue;
      final t = clamp01(flight.t);
      final at = flightPath(flight.from.center, to.center, t);
      final swell = 1 + math.sin(t * math.pi) * .18;
      final box = Size.lerp(flight.from.size, to.size, Curves.easeInOut.transform(t))! * swell;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(math.sin(t * math.pi) * .22);
      paintGear(
        canvas,
        flight.look,
        Rect.fromCenter(center: Offset.zero, width: box.width, height: box.height),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FlightPainter old) => old.motion != motion;
}

/// The arc a flying thing follows: up out of the list, over, and down.
Offset flightPath(Offset from, Offset to, double t) {
  final e = Motion.cross.transform(clamp01(t));
  final top = Offset(lerp(from.dx, to.dx, .45), math.min(from.dy, to.dy) - 70);
  return Offset.lerp(Offset.lerp(from, top, e), Offset.lerp(top, to, e), e)!;
}
