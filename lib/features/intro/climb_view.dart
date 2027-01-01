import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart' show Air;
import 'climb_painter.dart';
import 'climb_world.dart';

/// The climb, seen from beside it: the far range at the back, the slope with the
/// walker in front. [climb] runs from 0 at the village to 3 at the summit.
///
/// The splash shows it at 0, so that the welcome can begin in the same place.
class ClimbView extends StatefulWidget {
  const ClimbView({required this.climb, super.key});

  final ValueListenable<double> climb;

  static Air get air => ClimbWorld.range.air;

  /// It is dark in the village and the sun is up at the summit.
  static double hourAt(double climb) {
    const hours = [4.65, 5.15, 5.75, 7.1];
    final u = climb.clamp(0.0, ClimbWorld.last);
    final i = u.floor().clamp(0, hours.length - 2);
    return lerp(hours[i], hours[i + 1], u - i);
  }

  @override
  State<ClimbView> createState() => _ClimbViewState();
}

class _ClimbViewState extends State<ClimbView> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(3);
  late final Ticker _ticker = createTicker((d) => _time.value = 3 + d.inMicroseconds / 1e6);
  ClimbWorld? _world;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = Motion.reduced(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        var world = _world;
        if (world == null || world.size != size) world = _world = ClimbWorld(size);
        return Transform.flip(
          flipX: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(
                child: _Range(world: world, climb: widget.climb),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: ClimbPainter(
                    world: world,
                    climb: widget.climb,
                    hourAt: ClimbView.hourAt,
                    time: _time,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// The far mountains. They stand over the village, and sink as you climb.
class _Range extends StatelessWidget {
  const _Range({required this.world, required this.climb});

  final ClimbWorld world;
  final ValueListenable<double> climb;

  @override
  Widget build(BuildContext context) => OverflowBox(
    alignment: Alignment.topLeft,
    minWidth: world.rangeSize.width,
    maxWidth: world.rangeSize.width,
    minHeight: world.rangeSize.height,
    maxHeight: world.rangeSize.height,
    child: ValueListenableBuilder(
      valueListenable: climb,
      builder: (_, u, _) => Transform.translate(
        offset: world.rangeAt(u),
        child: Diorama(
          scene: ClimbWorld.range,
          hour: ClimbView.hourAt(u),
          // An old moon: only its halo shows, behind the first peak.
          moonPhase: .9,
        ),
      ),
    ),
  );
}
