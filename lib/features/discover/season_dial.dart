import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'season_data.dart';
import 'season_ring.dart';

/// Where the year stands, in months from January. Turning on past December is
/// fine: month 12 is January again.
class YearTurn {
  YearTurn({required TickerProvider vsync, required int month})
    : at = AnimationController.unbounded(vsync: vsync, value: month - 1);

  final AnimationController at;

  static int monthAt(double turn) => turn.round() % 12 + 1;

  /// 1 to 12.
  int get month => monthAt(at.value);

  /// Lets go at [speed] months a second and comes to rest on a month.
  void release(double speed, {required bool still}) {
    final glide = FrictionSimulation(.03, at.value, speed).finalX;
    final goal = glide.clamp(at.value - 6, at.value + 6).roundToDouble();
    settle(goal, speed: speed, still: still);
  }

  void settle(double goal, {double speed = 0, required bool still}) {
    if (still) {
      at.value = goal;
      return;
    }
    at.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 620),
          bounce: .12,
        ),
        at.value,
        goal,
        speed,
        snapToEnd: true,
      ),
    );
  }

  /// One month on or back.
  void step(int months, {required bool still}) =>
      settle(at.value.roundToDouble() + months, still: still);

  /// The short way round to [month].
  void goTo(int month, {required bool still}) {
    var away = (month - 1 - at.value.round()) % 12;
    if (away > 6) away -= 12;
    step(away, still: still);
  }

  void dispose() => at.dispose();
}

/// The year as a wheel, turned with a thumb. The sun stands behind the month
/// at the top, and in the middle lies one and the same meadow, living through
/// that month.
class SeasonDial extends StatefulWidget {
  const SeasonDial({
    required this.year,
    required this.counts,
    required this.now,
    required this.size,
    super.key,
  });

  final YearTurn year;

  /// Treks at their best, by month.
  final List<int> counts;
  final int now;
  final double size;

  @override
  State<SeasonDial> createState() => _SeasonDialState();
}

class _SeasonDialState extends State<SeasonDial> {
  SeasonRing? _ring;
  double _angle = 0, _moved = 0;

  /// This finger came down on a wheel that was still turning fast.
  bool _caught = false;

  Offset get _centre => Offset(widget.size / 2, widget.size / 2);
  bool get _still => Motion.reduced(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cut();
  }

  @override
  void didUpdateWidget(SeasonDial old) {
    super.didUpdateWidget(old);
    if (old.now != widget.now || old.year != widget.year || old.size != widget.size) _cut();
  }

  void _cut() {
    _ring?.dispose();
    _ring = SeasonRing(
      turn: widget.year.at,
      counts: widget.counts,
      now: widget.now,
      palette: context.palette,
      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
    );
  }

  @override
  void dispose() {
    _ring?.dispose();
    super.dispose();
  }

  double _angleOf(Offset at) => (at - _centre).direction;

  void _grab(DragStartDetails d) {
    final at = widget.year.at;
    _caught = at.isAnimating && at.velocity.abs() > 1;
    at.stop();
    _angle = _angleOf(d.localPosition);
    _moved = 0;
  }

  void _drag(DragUpdateDetails d) {
    final angle = _angleOf(d.localPosition);
    var by = angle - _angle;
    if (by > math.pi) by -= 2 * math.pi;
    if (by < -math.pi) by += 2 * math.pi;
    _angle = angle;
    _moved += by.abs() * widget.size / 2;
    widget.year.at.value -= by / (math.pi / 6);
  }

  void _drop(DragEndDetails d) {
    if (_moved < 6) {
      // Whoever stops a turning wheel wants the month that is at the top now.
      return _caught ? widget.year.release(0, still: _still) : _tapAt(d.localPosition);
    }
    final arm = d.localPosition - _centre;
    final speed = d.velocity.pixelsPerSecond;
    final spin = (arm.dx * speed.dy - arm.dy * speed.dx) / math.max(1, arm.distanceSquared);
    widget.year.release(-spin / (math.pi / 6), still: _still);
  }

  /// A tap on a month brings that month to the top.
  void _tapAt(Offset at) {
    final fromTop = (_angleOf(at) + math.pi / 2) / (math.pi / 6);
    final away = (fromTop + 6) % 12 - 6;
    widget.year.settle((widget.year.at.value + away).roundToDouble(), still: _still);
  }

  @override
  Widget build(BuildContext context) {
    final hole = SeasonRing.hole(widget.size / 2);
    return SizedBox.square(
      dimension: widget.size,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _RimRecognizer: GestureRecognizerFactoryWithHandlers<_RimRecognizer>(
            _RimRecognizer.new,
            (r) => r
              ..within = ((at) {
                final away = (at - _centre).distance;
                return away > hole - 6 && away < widget.size / 2 + 12;
              })
              ..onStart = _grab
              ..onUpdate = _drag
              ..onEnd = _drop,
          ),
          // In the middle only a sideways swipe turns the year, so the page
          // can still be scrolled from there.
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
                HorizontalDragGestureRecognizer.new,
                (r) => r
                  ..onStart = ((_) => widget.year.at.stop())
                  ..onUpdate = ((d) => widget.year.at.value -= d.delta.dx / 90)
                  ..onEnd = ((d) =>
                      widget.year.release(-d.velocity.pixelsPerSecond.dx / 90, still: _still)),
              ),
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: SeasonRingPainter(_ring!))),
            ),
            SizedBox.square(
              dimension: hole * 2,
              child: RepaintBoundary(
                child: ClipOval(child: _YearScene(year: widget.year)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Takes a drag at once when it begins on the rim, before the page can scroll
/// away with it.
class _RimRecognizer extends PanGestureRecognizer {
  _RimRecognizer();

  bool Function(Offset at) within = (_) => true;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      within(event.localPosition) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// The meadow in the month at the top, melting into the next one on the way.
class _YearScene extends StatefulWidget {
  const _YearScene({required this.year});

  final YearTurn year;

  @override
  State<_YearScene> createState() => _YearSceneState();
}

class _YearSceneState extends State<_YearScene> {
  final _shift = ValueNotifier(Offset.zero);
  late int _from = widget.year.at.value.floor();

  @override
  void initState() {
    super.initState();
    widget.year.at.addListener(_turned);
  }

  void _turned() {
    final at = widget.year.at.value;
    // The ground gives a little sideways between two months.
    _shift.value = Offset(math.sin(at * 2 * math.pi) * .7, 0);
    if (at.floor() != _from) setState(() => _from = at.floor());
  }

  @override
  void dispose() {
    widget.year.at.removeListener(_turned);
    _shift.dispose();
    super.dispose();
  }

  Widget _month(int turn) =>
      Diorama(key: ValueKey(turn % 12), scene: sceneOf(turn % 12 + 1), shift: _shift);

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _month(_from),
      FadeTransition(
        key: ValueKey('over ${(_from + 1) % 12}'),
        opacity: _Between(widget.year.at, _from),
        child: _month(_from + 1),
      ),
    ],
  );
}

/// How far the year has come from month [from] to the one after it, 0 to 1.
class _Between extends Animation<double> with AnimationWithParentMixin<double> {
  _Between(this.parent, this.from);

  @override
  final Animation<double> parent;
  final int from;

  @override
  double get value => Curves.easeInOut.transform((parent.value - from).clamp(0.0, 1.0));
}

/// "January, Shishir, winter"
String monthInWords(int month) {
  final ritu = Ritu.of(month);
  return '${Format.month(month)}, ${ritu.label}, ${ritu.english.toLowerCase()}';
}
