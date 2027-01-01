import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/theme/space.dart';
import '../core/ui/controls.dart';
import '../domain/domain.dart';
import 'trek_stone.dart';

/// Milestones along a road. They settle one at a time, grow as they arrive,
/// and the country behind each arch slides as you pass it.
class StoneRail extends StatefulWidget {
  const StoneRail({
    required this.treks,
    this.width = 216,
    this.height,
    this.noteFor,
    this.canSave = true,
    super.key,
  });

  final List<Trek> treks;
  final double width;
  final double? height;

  /// A short status for each stone.
  final ({String text, Tone tone})? Function(Trek trek)? noteFor;
  final bool canSave;

  @override
  State<StoneRail> createState() => _StoneRailState();
}

class _StoneRailState extends State<StoneRail> {
  final _scroll = ScrollController();
  final _shifts = <ValueNotifier<Offset>>[];

  static const _gap = 14.0;

  double get _step => widget.width + _gap;
  double get _height => widget.height ?? widget.width * 1.5;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_slide);
    _fill();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _slide();
  }

  @override
  void didUpdateWidget(StoneRail old) {
    super.didUpdateWidget(old);
    _fill();
    _slide();
  }

  void _fill() {
    while (_shifts.length < widget.treks.length) {
      _shifts.add(ValueNotifier(Offset.zero));
    }
  }

  void _slide() {
    if (Motion.reduced(context)) return;
    final at = _scroll.hasClients ? _scroll.offset / _step : 0.0;
    for (final (i, s) in _shifts.indexed) {
      // No land is drawn any further out than this.
      s.value = Offset(((i - at) * .8).clamp(-1, 1), 0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final s in _shifts) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: EdgeInsets.only(left: Space.sideOf(context), right: Space.sideOf(context) - _gap),
      physics: _StonePhysics(_step),
      itemExtent: _step,
      itemCount: widget.treks.length,
      itemBuilder: (context, i) {
        final trek = widget.treks[i];
        final note = widget.noteFor?.call(trek);
        return AnimatedBuilder(
          animation: _scroll,
          builder: (context, child) {
            final away = i - (_scroll.hasClients ? _scroll.offset / _step : 0.0);
            final near = Motion.reduced(context) ? 1.0 : clamp01(1 - away.abs());
            return Transform.scale(
              scale: lerp(.94, 1, near),
              alignment: Alignment.bottomLeft,
              child: child,
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(right: _gap),
            child: TrekStone(
              trek: trek,
              width: widget.width,
              height: _height,
              shift: _shifts[i],
              note: note?.text,
              noteTone: note?.tone ?? Tone.plain,
              canSave: widget.canSave,
            ),
          ),
        );
      },
    ),
  );
}

/// Comes to rest with a stone at the margin.
class _StonePhysics extends ScrollPhysics {
  const _StonePhysics(this.step, {super.parent});

  final double step;

  @override
  _StonePhysics applyTo(ScrollPhysics? ancestor) =>
      _StonePhysics(step, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics p, double velocity) {
    if ((velocity <= 0 && p.pixels <= p.minScrollExtent) ||
        (velocity >= 0 && p.pixels >= p.maxScrollExtent)) {
      return super.createBallisticSimulation(p, velocity);
    }
    final coast = p.pixels + velocity * .16;
    final target = ((coast / step).round() * step).clamp(p.minScrollExtent, p.maxScrollExtent);
    final tolerance = toleranceFor(p);
    if ((target - p.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, p.pixels, target, velocity, tolerance: tolerance);
  }

  @override
  SpringDescription get spring => SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 420),
    bounce: .05,
  );

  @override
  bool get allowImplicitScrolling => false;
}
