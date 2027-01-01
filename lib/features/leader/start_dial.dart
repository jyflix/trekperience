import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';

/// A time of day, set by turning a wheel painted with that day's sky: black
/// before dawn, gold at sunrise. It clicks every quarter of an hour.
///
/// The buttons on both sides do the same one click at a time, for gloves and
/// for screen readers.
class StartDial extends StatefulWidget {
  const StartDial({
    required this.label,
    required this.minutes,
    required this.onChanged,
    required this.sunrise,
    required this.sunset,
    this.lowest = 0,
    super.key,
  });

  /// What the time is for, such as "We walk at".
  final String label;

  /// Minutes after midnight.
  final int minutes;
  final ValueChanged<int> onChanged;

  /// Hours of the day, for the two suns on the wheel.
  final double sunrise, sunset;

  /// The earliest it can be turned to, in minutes.
  final int lowest;

  static const step = 15;
  static const _latest = 23 * 60 + 45;

  @override
  State<StartDial> createState() => _StartDialState();
}

class _StartDialState extends State<StartDial> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController.unbounded(vsync: this, value: widget.minutes.toDouble());
  late int _said = widget.minutes;
  bool _held = false;

  /// How far a finger travels for an hour.
  static const _hour = 78.0;

  @override
  void didUpdateWidget(StartDial old) {
    super.didUpdateWidget(old);
    if (widget.minutes == _said) return;
    _said = widget.minutes;
    _rollTo(widget.minutes);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _rollTo(int minutes, {double velocity = 0}) {
    Motion.reduced(context)
        ? _turn.value = minutes.toDouble()
        : _turn.animateWith(
            SpringSimulation(Motion.give, _turn.value, minutes.toDouble(), velocity),
          );
  }

  int _click(double minutes) => ((minutes / StartDial.step).round() * StartDial.step).clamp(
    (widget.lowest / StartDial.step).ceil() * StartDial.step,
    StartDial._latest,
  );

  void _say(int minutes) {
    if (minutes == _said) return;
    _said = minutes;
    Haptics.tick();
    widget.onChanged(minutes);
  }

  void _step(int by) {
    final to = _click((_said + by).toDouble());
    _say(to);
    _rollTo(to);
  }

  void _drag(DragUpdateDetails drag) {
    final low = widget.lowest - 20.0, high = StartDial._latest + 20.0;
    _turn.value = (_turn.value - drag.primaryDelta! / _hour * 60).clamp(low, high);
    _say(_click(_turn.value));
  }

  void _letGo(DragEndDetails drag) {
    _held = false;
    final speed = -drag.primaryVelocity! / _hour * 60;
    // It coasts a little, then drops into the nearest click.
    final to = _click(_turn.value + speed * .12);
    _say(to);
    _rollTo(to, velocity: speed.clamp(-600, 600));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final screen = MediaQuery.sizeOf(context).width;
    final now = DateTime(2000).add(Duration(minutes: _said));
    String at(int minutes) => Format.time(DateTime(2000, 1, 1, 0, minutes));
    final earlier = _click((_said - StartDial.step).toDouble());
    final later = _click((_said + StartDial.step).toDouble());
    return Column(
      children: [
        ExcludeSemantics(child: Text(widget.label, style: Type.body.soft(context))),
        const SizedBox(height: 2),
        Row(
          children: [
            RoundAction(
              icon: Icons.remove_rounded,
              label: '15 minutes earlier',
              size: 52,
              onPressed: earlier == _said ? null : () => _step(-StartDial.step),
            ),
            Expanded(
              child: Semantics(
                container: true,
                label: widget.label,
                value: Format.time(now),
                increasedValue: at(later),
                decreasedValue: at(earlier),
                onIncrease: () => _step(StartDial.step),
                onDecrease: () => _step(-StartDial.step),
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    Format.time(now),
                    textScaler: TextScaler.noScaling,
                    style: Type.figure(62, weight: 700).ink(context),
                  ),
                ),
              ),
            ),
            RoundAction(
              icon: Icons.add_rounded,
              label: '15 minutes later',
              size: 52,
              onPressed: later == _said ? null : () => _step(StartDial.step),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _held = true;
            _turn.stop();
          },
          onHorizontalDragUpdate: _drag,
          onHorizontalDragEnd: _letGo,
          onHorizontalDragCancel: () {
            if (_held) _rollTo(_said);
            _held = false;
          },
          child: SizedBox(
            height: 112,
            // Out of the page's margins: a wheel has no edges.
            child: OverflowBox(
              minWidth: screen,
              maxWidth: screen,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _WheelPainter(
                    _turn,
                    c: c,
                    sunrise: widget.sunrise,
                    sunset: widget.sunset,
                    hour: _hour,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The upper part of a large wheel. Its rim is the sky from midnight to
/// midnight; the needle on top stands still and the wheel turns below it.
class _WheelPainter extends CustomPainter {
  _WheelPainter(
    this.turn, {
    required this.c,
    required this.sunrise,
    required this.sunset,
    required this.hour,
  }) : super(repaint: turn);

  final Animation<double> turn;
  final Palette c;
  final double sunrise, sunset;

  /// Length of an hour on the rim.
  final double hour;

  static const _radius = 430.0, _rim = 62.0, _top = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, _top + _radius);
    final now = turn.value / 60;
    double angle(double at) => (at - now) * hour / _radius;
    final reach = math.asin(math.min(1, (size.width / 2 + 30) / (_radius - _rim))) * _radius / hour;
    final from = math.max(0.0, now - reach), to = math.min(24.0, now + reach);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);

    final middle = Rect.fromCircle(center: centre, radius: _radius - _rim / 2);
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _rim;
    const slice = .125;
    for (var at = (from / slice).floor() * slice; at < to; at += slice) {
      final end = math.min(at + slice, 24.0);
      canvas.drawArc(
        middle,
        angle(at) - math.pi / 2,
        (end - at) * hour / _radius + .002,
        false,
        band..color = _sky(at),
      );
    }

    for (var quarter = (from * 4).ceil(); quarter <= (to * 4).floor(); quarter++) {
      final at = quarter / 4, whole = quarter % 4 == 0;
      final ink = Light.at(at).wantsWhiteText ? Colors.white : const Color(0xFF0E1D26);
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(angle(at))
        ..drawLine(
          const Offset(0, -_radius + 5),
          Offset(
            0,
            -_radius +
                (whole
                    ? 19
                    : quarter.isEven
                    ? 14
                    : 11),
          ),
          Paint()
            ..color = ink.withValues(alpha: whole ? .95 : .6)
            ..strokeWidth = whole ? 2.4 : 1.6
            ..strokeCap = StrokeCap.round,
        );
      if (whole) {
        final words = TextPainter(
          text: TextSpan(
            text: '${(quarter ~/ 4 + 11) % 12 + 1}',
            style: Type.figure(21).copyWith(color: ink),
            children: [
              TextSpan(
                text: quarter ~/ 4 % 24 < 12 ? ' am' : ' pm',
                style: Type.caption.copyWith(color: ink, letterSpacing: 0),
              ),
            ],
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        words
          ..paint(canvas, Offset(-words.width / 2, -_radius + 27))
          ..dispose();
      }
      canvas.restore();
    }

    for (final sun in [sunrise, sunset]) {
      if (sun < from || sun > to) continue;
      final at = angle(sun) - math.pi / 2;
      final on = centre + Offset(math.cos(at), math.sin(at)) * (_radius + 1);
      canvas
        ..drawCircle(on, 11, Paint()..color = c.ground)
        ..drawCircle(on, 8, Paint()..color = c.sun);
    }

    // The needle: a notch that the wheel turns under.
    final tip = Offset(size.width / 2, _top);
    canvas
      ..drawLine(
        tip.translate(0, -2),
        tip.translate(0, 19),
        Paint()
          ..color = c.ground
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      )
      ..drawLine(
        tip.translate(0, -6),
        tip.translate(0, 19),
        Paint()
          ..color = c.danger
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round,
      )
      ..drawPath(
        Path()
          ..moveTo(tip.dx - 9, 4)
          ..lineTo(tip.dx + 9, 4)
          ..lineTo(tip.dx, 20)
          ..close(),
        Paint()..color = c.danger,
      )
      ..restore();
  }

  static Color _sky(double at) {
    final light = Light.at(at);
    return Color.lerp(light.skyTop, light.skyLow, .45)!;
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.c != c || old.sunrise != sunrise || old.sunset != sunset;
}
