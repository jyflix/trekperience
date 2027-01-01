import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import 'booking_ridge_painter.dart';

/// The top of the booking flow: a climb with one stop for each step.
///
/// The people on the booking walk it. Going on takes them up, going back takes
/// them down, someone who is added catches up with the rest, and a mule joins
/// when it is to carry the rucksacks. The sun comes up as they get higher.
class BookingRidge extends StatefulWidget {
  const BookingRidge({
    required this.title,
    required this.scene,
    required this.stops,
    required this.at,
    required this.reached,
    required this.people,
    required this.mule,
    required this.onStop,
    required this.onBack,
    super.key,
  });

  final String title;
  final SceneSpec scene;
  final List<String> stops;

  /// Where the group is, in stops. Goes through every value in between.
  final ValueListenable<double> at;

  /// The stop they are at or on their way to.
  final int reached;
  final int people;
  final bool mule;

  /// Called for a stop that lies behind them.
  final ValueChanged<int> onStop;
  final VoidCallback onBack;

  /// Height below the status bar.
  static const height = 132.0;

  @override
  State<BookingRidge> createState() => _BookingRidgeState();
}

class _BookingRidgeState extends State<BookingRidge> with TickerProviderStateMixin {
  /// How many people are on the ridge. In between while one is catching up.
  late final _people = AnimationController.unbounded(vsync: this, value: widget.people.toDouble());
  late final _mule = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: widget.mule ? 1 : 0,
  );

  /// Towards the left while they go back down.
  final _down = ValueNotifier(false);
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _last = widget.at.value;
    widget.at.addListener(_look);
  }

  void _look() {
    final now = widget.at.value;
    if ((now - _last).abs() < .0005) return;
    _down.value = now < _last && (now - now.roundToDouble()).abs() > .004;
    _last = now;
  }

  @override
  void didUpdateWidget(BookingRidge old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) {
      old.at.removeListener(_look);
      widget.at.addListener(_look);
    }
    final still = Motion.reduced(context);
    if (old.people != widget.people) {
      final to = widget.people.toDouble();
      still
          ? _people.value = to
          : _people.animateTo(
              to,
              duration: const Duration(milliseconds: 1100),
              curve: Motion.cross,
            );
    }
    if (old.mule != widget.mule) {
      still ? _mule.value = widget.mule ? 1 : 0 : _mule.animateTo(widget.mule ? 1 : 0);
    }
  }

  @override
  void dispose() {
    widget.at.removeListener(_look);
    _people.dispose();
    _mule.dispose();
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final c = context.palette;
    return AnnotatedRegion(
      value: TrailTheme.overScene,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: SizedBox(
          height: top + BookingRidge.height,
          child: LayoutBuilder(
            builder: (context, box) {
              final size = Size(box.maxWidth, top + BookingRidge.height);
              final shape = RidgeShape(size, widget.stops.length);
              return Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: BookingRidgePainter(
                          shape: shape,
                          scene: widget.scene,
                          at: widget.at,
                          people: _people,
                          mule: _mule,
                          down: _down,
                          ground: c.ground,
                          ink: c.ink,
                          faint: c.inkFaint,
                          sun: c.sun,
                          line: c.line,
                          stone: c.night ? c.sunken : c.surface,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: Space.sideOf(context),
                    right: 76,
                    top: top + 6,
                    child: Row(
                      children: [
                        RoundAction(
                          icon: Icons.arrow_back_rounded,
                          label: 'Back',
                          onScene: true,
                          onPressed: widget.onBack,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Type.heading.copyWith(
                                color: Colors.white,
                                shadows: const [Shadow(color: Color(0x80071C2E), blurRadius: 10)],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < widget.stops.length; i++) _stop(context, shape, i),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _stop(BuildContext context, RidgeShape shape, int i) {
    final at = shape.stop(i);
    final wide = shape.size.width / widget.stops.length;
    final done = i < widget.reached, here = i == widget.reached;
    final state = here ? 'you are here' : (done ? 'done, tap to go back' : 'still to come');
    return Positioned(
      left: lerp(at.dx - wide / 2, (i * wide), .35),
      width: wide,
      top: at.dy - 22,
      bottom: 0,
      child: Semantics(
        button: done,
        // The path climbs, and would otherwise be read out from the top down.
        sortKey: OrdinalSortKey(i.toDouble()),
        label: '${widget.stops[i]}, step ${i + 1} of ${widget.stops.length}, $state',
        excludeSemantics: true,
        onTap: done ? () => widget.onStop(i) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: done ? () => widget.onStop(i) : null,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 32),
              child: AnimatedDefaultTextStyle(
                duration: Motion.base,
                style: here
                    ? Type.smallStrong.ink(context)
                    : done
                    ? Type.small.ink(context)
                    : Type.small.faint(context),
                child: Text(widget.stops[i], maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
