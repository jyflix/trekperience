import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/domain.dart';

/// What a [ReadingStone] measures.
class Gauge {
  const Gauge({
    required this.name,
    required this.unit,
    required this.least,
    required this.most,
    required this.usual,
    required this.reach,
    required this.tick,
    required this.numbered,
    required this.asks,
  });

  /// Oxygen in the blood. [asks] says from which value it is worth a second
  /// look, which depends on the height.
  factory Gauge.oxygen({required bool Function(int value) asks}) => Gauge(
    name: 'Oxygen',
    unit: '%',
    least: 50,
    most: 100,
    usual: 92,
    reach: 15,
    tick: 1,
    numbered: 5,
    asks: asks,
  );

  factory Gauge.pulse({required bool Function(int value) asks}) => Gauge(
    name: 'Pulse',
    unit: '',
    least: 35,
    most: 200,
    usual: 84,
    reach: 6,
    tick: 2,
    numbered: 10,
    asks: asks,
  );

  final String name, unit;
  final int least, most;

  /// Where the tape rests for somebody who has never been measured. Only a
  /// place to start from: it counts for nothing until a finger has been on it.
  final int usual;

  /// How far a finger moves for one step, in pixels.
  final double reach;

  /// Steps between two marks on the tape, and between two written numbers.
  final int tick, numbered;
  final bool Function(int value) asks;
}

/// A number on a milestone, set by pushing it up or pulling it down. A tape runs
/// past it the way it does in an altimeter, so the next numbers are in sight.
///
/// The stone is bare until the number has been set. Then its cap is painted:
/// green, or red when the number asks for a second look.
class ReadingStone extends StatefulWidget {
  const ReadingStone({
    required this.gauge,
    required this.value,
    required this.last,
    required this.lastSaid,
    required this.onChanged,
    super.key,
  });

  final Gauge gauge;

  /// Null until it has been set.
  final int? value;

  /// The reading before this one, marked on the tape.
  final int? last;

  /// The same in words: "91 last evening".
  final String? lastSaid;

  /// Null shows a number that has been saved and stays as it is.
  final ValueChanged<int>? onChanged;

  static const height = 226.0, _cap = .36;

  @override
  State<ReadingStone> createState() => _ReadingStoneState();
}

class _ReadingStoneState extends State<ReadingStone> with SingleTickerProviderStateMixin {
  late final _tape = AnimationController.unbounded(
    vsync: this,
    value: (widget.value ?? widget.last ?? widget.gauge.usual).toDouble(),
  )..addListener(_follow);
  final _numbers = <(int, Color), TextPainter>{};
  late int _shown = _tape.value.round();

  @override
  void didUpdateWidget(ReadingStone old) {
    super.didUpdateWidget(old);
    final value = widget.value;
    if (value != null && value != _shown && !_tape.isAnimating) {
      _shown = value;
      _tape.value = value.toDouble();
    }
  }

  @override
  void dispose() {
    _tape.dispose();
    for (final painter in _numbers.values) {
      painter.dispose();
    }
    super.dispose();
  }

  void _follow() {
    final now = _tape.value.round();
    if (now == _shown) return;
    _shown = now;
    Haptics.tick();
    widget.onChanged?.call(now);
  }

  double _within(double value) =>
      value.clamp(widget.gauge.least.toDouble(), widget.gauge.most.toDouble());

  /// The number under the finger counts from the first touch, also when it is
  /// already the right one.
  void _take() {
    if (widget.value == null) widget.onChanged?.call(_shown);
  }

  void _glide(int to) {
    _take();
    if (Motion.reduced(context)) {
      _tape.value = to.toDouble();
    } else {
      _tape.animateTo(to.toDouble(), duration: Motion.base, curve: Motion.ascend);
    }
  }

  void _step(int by) =>
      _glide(_within((_tape.isAnimating ? _shown : _tape.value) + by * 1.0).round());

  @override
  Widget build(BuildContext context) {
    final c = context.palette, gauge = widget.gauge;
    final isSet = widget.value != null, isOpen = widget.onChanged != null;
    final asks = isSet && gauge.asks(widget.value!);
    final ink = isSet || !c.night ? StonePaint.ink : const Color(0xFFD5DEE3);
    return Column(
      children: [
        Semantics(
          slider: true,
          label: gauge.name,
          value: isSet
              ? '${widget.value}${gauge.unit}${asks ? ', asks for a second look' : ''}'
              : 'Not set',
          hint: widget.lastSaid,
          increasedValue: isOpen ? '${_within(_shown + 1)}' : null,
          decreasedValue: isOpen ? '${_within(_shown - 1)}' : null,
          onIncrease: isOpen ? () => _step(1) : null,
          onDecrease: isOpen ? () => _step(-1) : null,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isOpen
                ? () {
                    Haptics.land();
                    _take();
                  }
                : null,
            onVerticalDragStart: isOpen ? (_) => _take() : null,
            onVerticalDragUpdate: isOpen
                ? (drag) => _tape.value = _within(_tape.value - drag.primaryDelta! / gauge.reach)
                : null,
            onVerticalDragEnd: isOpen
                ? (drag) => _glide(
                    _within(_tape.value - (drag.primaryVelocity ?? 0) / gauge.reach * .09).round(),
                  )
                : null,
            child: LayoutBuilder(
              builder: (context, box) => SizedBox(
                height: ReadingStone.height,
                child: Stack(
                  children: [
                    RoadStone(
                      cap: asks ? Palette.day.danger : Role.leader.cap,
                      unpainted: !isSet,
                      width: box.maxWidth - 6,
                      height: ReadingStone.height,
                      capShare: ReadingStone._cap,
                      planted: false,
                      seed: gauge.name.length,
                    ),
                    Positioned.fill(
                      right: 6,
                      top: ReadingStone.height * ReadingStone._cap + 6,
                      bottom: 8,
                      child: CustomPaint(
                        painter: _Tape(
                          gauge: gauge,
                          at: _tape,
                          last: widget.last,
                          ink: ink,
                          numbers: _numbers,
                        ),
                      ),
                    ),
                    _written(context, isSet: isSet, asks: asks, ink: ink),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isOpen) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              _Step(
                icon: Icons.remove_rounded,
                label: '${gauge.name} down',
                onTap: () => _step(-1),
              ),
              const SizedBox(width: 10),
              _Step(icon: Icons.add_rounded, label: '${gauge.name} up', onTap: () => _step(1)),
            ],
          ),
        ],
      ],
    );
  }

  /// The name on the cap, the number on the face and the last one at its foot.
  Widget _written(
    BuildContext context, {
    required bool isSet,
    required bool asks,
    required Color ink,
  }) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Column(
        children: [
          SizedBox(
            height: ReadingStone.height * ReadingStone._cap,
            child: Align(
              alignment: const Alignment(0, .5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (asks) ...[
                    const Icon(Icons.flag_rounded, size: 20, color: Colors.white),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    widget.gauge.name,
                    style: Type.heading.copyWith(color: isSet ? Colors.white : ink),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 46, right: 8),
              child: Center(
                child: AnimatedBuilder(
                  animation: _tape,
                  builder: (_, _) => FittedBox(
                    child: Text.rich(
                      TextSpan(
                        text: '${_tape.value.round()}',
                        children: [
                          if (widget.gauge.unit.isNotEmpty)
                            TextSpan(text: widget.gauge.unit, style: Type.figure(28, weight: 560)),
                        ],
                      ),
                      style: Type.figure(68)
                          .copyWith(color: ink.withValues(alpha: isSet ? 1 : .42)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
            child: SnugText(
              isSet || widget.onChanged == null ? widget.lastSaid ?? ' ' : 'Push up or down',
              align: TextAlign.center,
              style: Type.caption.copyWith(
                fontSize: 13,
                color: isSet || !context.palette.night
                    ? StonePaint.inkSoft
                    : const Color(0xFFD5DEE3),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The marks that run past. Larger numbers wait below, so pushing up brings more.
class _Tape extends CustomPainter {
  _Tape({
    required this.gauge,
    required this.at,
    required this.last,
    required this.ink,
    required this.numbers,
  }) : super(repaint: at);

  final Gauge gauge;
  final Animation<double> at;
  final int? last;
  final Color ink;

  /// Laid out once each and kept by the widget.
  final Map<(int, Color), TextPainter> numbers;

  static const _foot = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final height = size.height - _foot, middle = height / 2;
    final reach = middle / gauge.reach;
    double y(num value) => middle + (value - at.value) * gauge.reach;
    double seen(double y) => clamp01((middle - (y - middle).abs()) / (middle * .4));

    final from = math.max(gauge.least, (at.value - reach).floor());
    final to = math.min(gauge.most, (at.value + reach).ceil());
    for (var value = from; value <= to; value++) {
      final asks = gauge.asks(value), here = y(value), alpha = seen(here);
      if (asks) {
        canvas.drawRect(
          Rect.fromCenter(center: Offset(2, here), width: 4, height: gauge.reach + .5),
          Paint()..color = Palette.day.danger.withValues(alpha: alpha),
        );
      }
      if (value % gauge.tick != 0) continue;
      final isNumbered = value % gauge.numbered == 0;
      canvas.drawLine(
        Offset(8, here),
        Offset(isNumbered ? 18 : 13, here),
        Paint()
          ..color = ink.withValues(alpha: alpha * (isNumbered ? .85 : .4))
          ..strokeWidth = isNumbered ? 2 : 1.4
          ..strokeCap = StrokeCap.round,
      );
      // Under the pointer stands the large number.
      if (isNumbered && alpha > .5 && (here - middle).abs() > 11) {
        final text = _number(value);
        text.paint(canvas, Offset(22, here - text.height / 2));
      }
    }

    // Which number counts.
    canvas.drawPath(
      Path()
        ..moveTo(21, middle)
        ..lineTo(31, middle - 6)
        ..lineTo(31, middle + 6)
        ..close(),
      Paint()..color = ink,
    );
    if (last case final before?) {
      // Out of sight it waits at the edge, so it is clear which way it lies.
      final spot = Offset(10.5, y(before).clamp(5.0, height - 5));
      canvas
        ..drawCircle(spot, 6.5, Paint()..color = StonePaint.white)
        ..drawCircle(spot, 4.6, Paint()..color = Role.leader.cap);
    }
  }

  TextPainter _number(int value) => numbers[(value, ink)] ??= TextPainter(
    text: TextSpan(
      text: '$value',
      style: Type.figure(14, weight: 560).copyWith(color: ink.withValues(alpha: .62)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_Tape old) => old.last != last || old.ink != ink || old.gauge != gauge;
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Pressable(
      onTap: onTap,
      depth: .07,
      label: label,
      focusRadius: Corners.controlAll,
      child: Container(
        height: 54,
        decoration: BoxDecoration(color: context.palette.sunken, borderRadius: Corners.controlAll),
        child: Icon(icon, size: 28, color: context.palette.ink),
      ),
    ),
  );
}
