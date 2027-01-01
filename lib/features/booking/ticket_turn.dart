import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import 'ticket_layout.dart';
import 'ticket_paper.dart';

/// Builds one side of a ticket. [light] is where the light falls across it.
typedef TicketSide = Widget Function(BuildContext context, ValueListenable<double> light);

/// A card with two sides that can be picked up and turned.
///
/// It follows a finger sideways, leans away from where it is pressed, and lets
/// go with a little give. As it turns, and as the phone tilts, light moves over
/// it. With less motion the sides fade into one another.
class TicketTurn extends StatefulWidget {
  const TicketTurn({
    required this.front,
    required this.back,
    required this.showBack,
    required this.onTurned,
    required this.stub,
    this.blow,
    super.key,
  });

  final TicketSide front;
  final TicketSide back;

  /// Which side is up. Changing it turns the ticket.
  final bool showBack;

  /// Someone turned it by hand.
  final ValueChanged<bool> onTurned;

  /// Height of the stub, for the outline.
  final double stub;

  /// Runs from 0 to 1 after something lands on the ticket: it dips and settles.
  final Animation<double>? blow;

  @override
  State<TicketTurn> createState() => _TicketTurnState();
}

class _TicketTurnState extends State<TicketTurn> with TickerProviderStateMixin {
  /// In half turns: even numbers show the front, odd ones the back.
  late final _turn = AnimationController.unbounded(vsync: this, value: widget.showBack ? 1 : 0)
    ..addListener(_follow);

  /// 1 while a finger presses on the ticket.
  late final _press = AnimationController.unbounded(vsync: this);

  /// The light passes over once when the ticket arrives.
  late final _arrive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  /// The half turn it is at or on its way to.
  late int _goal = widget.showBack ? 1 : 0;

  /// 0 shows the front, 1 the back. In between only when fading.
  late final _side = ValueNotifier<double>(_goal.toDouble());
  final _light = ValueNotifier<double>(-1);
  Offset _pressedAt = Offset.zero;
  double _dragged = 0;
  bool _started = false;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = Motion.reduced(context);
    if (_started) return;
    _started = true;
    _reduced ? _arrive.value = 1 : _arrive.forward();
  }

  @override
  void didUpdateWidget(TicketTurn old) {
    super.didUpdateWidget(old);
    if (widget.showBack != _goal.isOdd) _settle(_goal + (widget.showBack ? 1 : -1));
  }

  void _follow() {
    final t = _turn.value;
    _side.value = _reduced ? (t - 2 * (t / 2).round()).abs() : (t.round().isOdd ? 1 : 0);
  }

  void _settle(int goal, [double velocity = 0]) {
    _goal = goal;
    if (_reduced) {
      _turn.animateTo(goal.toDouble(), duration: Motion.base, curve: Curves.easeInOut);
      return;
    }
    _turn.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 740),
          bounce: .2,
        ),
        _turn.value,
        goal.toDouble(),
        velocity,
      ),
    );
  }

  void _lean(double to) {
    if (_reduced) return;
    _press.animateWith(SpringSimulation(Motion.give, _press.value, to, _press.velocity));
  }

  double get _width => context.size?.width ?? 1;

  /// About half the width of a ticket on a phone.
  static const _half = 170.0;

  void _drag(double pixels) {
    _dragged += pixels;
    if (!_reduced) _turn.value += pixels / (_width * .86);
  }

  void _letGo(double pixelsPerSecond) {
    _lean(0);
    final speed = pixelsPerSecond / (_width * .86);
    // A flick is enough; a slow drag has to get half-way.
    final wanted = _reduced
        ? (_dragged.abs() > 40 ? _goal + (_goal.isOdd ? -1 : 1) : _goal)
        : (_turn.value + speed * .18).round().clamp(_goal - 1, _goal + 1);
    if (wanted != _goal) Haptics.land();
    _settle(wanted, speed);
    widget.onTurned(wanted.isOdd);
  }

  void _tap() {
    _lean(0);
    Haptics.tap();
    _settle(_goal + (_goal.isOdd ? -1 : 1));
    widget.onTurned(_goal.isOdd);
  }

  @override
  void dispose() {
    _turn.dispose();
    _press.dispose();
    _arrive.dispose();
    _side.dispose();
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faces = SameHeight(
      children: [
        _Side(side: _side, back: false, child: widget.front(context, _light)),
        _Side(
          side: _side,
          back: true,
          child: Transform.flip(flipX: !_reduced, child: widget.back(context, _light)),
        ),
      ],
    );
    return TiltBuilder(
      builder: (context, tilt) => ValueListenableBuilder(
        valueListenable: _side,
        builder: (_, side, child) => Semantics(
          container: true,
          explicitChildNodes: true,
          label: side < .5 ? 'Your pass, front' : 'Your pass, back',
          onTap: _tap,
          onTapHint: 'turn it over',
          child: child,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (d) {
            final size = context.size ?? const Size(1, 1);
            _pressedAt = Offset(
              d.localPosition.dx / size.width * 2 - 1,
              d.localPosition.dy / size.height * 2 - 1,
            );
            _lean(1);
          },
          onTapCancel: () => _lean(0),
          onTap: _tap,
          onHorizontalDragStart: (_) => _dragged = 0,
          onHorizontalDragUpdate: (d) => _drag(d.primaryDelta!),
          onHorizontalDragEnd: (d) => _letGo(d.primaryVelocity ?? 0),
          child: AnimatedBuilder(
            animation: Listenable.merge([_turn, _press, _arrive, tilt, widget.blow]),
            builder: (_, child) => _posed(context, tilt.value, child!),
            child: faces,
          ),
        ),
      ),
    );
  }

  Widget _posed(BuildContext context, Offset tilt, Widget child) {
    final angle = _reduced ? 0.0 : -_turn.value * math.pi;
    final turned = math.sin(angle);

    // The light stands still while the ticket moves under it. Left alone, the
    // ticket only catches it at its edge, where it does not cross the print.
    const rest = 1.55;
    _light.value = _arrive.value < 1
        ? lerp(-.5, rest, Curves.easeInOut.transform(_arrive.value))
        : rest + math.sin(angle * 2) * 1.5 + tilt.dx * 1.8 + tilt.dy * .5;

    final u = widget.blow?.value ?? 0;
    final shock = _reduced || u == 0 || u == 1 ? 0.0 : math.exp(-5.5 * u) * math.sin(u * 21);
    final scale = 1 - shock * .03;
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, .0011)
      // It steps back as it turns, so that the near edge never comes closer
      // than the page and nothing around it is covered.
      ..translateByDouble(0, 0, turned.abs() * _half * .92, 1)
      ..rotateX(-tilt.dy * .05 + _press.value * _pressedAt.dy * .045 + shock * .06)
      ..rotateY(angle + tilt.dx * .07 - _press.value * _pressedAt.dx * .06)
      ..scaleByDouble(scale, scale, 1, 1);
    return Transform(
      transform: matrix,
      alignment: Alignment.center,
      child: CustomPaint(
        painter: _EdgePainter(
          stub: widget.stub,
          turned: clamp01(turned.abs() * 5),
          backUp: _turn.value.round().isOdd,
          color: Color.lerp(context.palette.line, context.palette.inkFaint, .35)!,
        ),
        child: child,
      ),
    );
  }
}

/// One of the two sides: painted, heard and touched only while it is up, but
/// always there, so that turning costs nothing.
class _Side extends StatelessWidget {
  const _Side({required this.side, required this.back, required this.child});

  final ValueListenable<double> side;
  final bool back;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: side,
    builder: (_, side, child) {
      final shown = back ? side : 1 - side;
      return TickerMode(
        enabled: shown > 0,
        child: IgnorePointer(
          ignoring: shown < .5,
          child: ExcludeSemantics(
            excluding: shown < .5,
            child: Opacity(opacity: clamp01(shown), child: child),
          ),
        ),
      );
    },
    child: child,
  );
}

/// The thickness of the card, seen only while it turns.
class _EdgePainter extends CustomPainter {
  const _EdgePainter({
    required this.stub,
    required this.turned,
    required this.backUp,
    required this.color,
  });

  final double stub;
  final double turned;
  final bool backUp;
  final Color color;

  static const _thick = 3.2;
  static const _slices = 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (turned <= 0) return;
    final shape = TicketClipper.outline(size, stub);
    final paint = Paint()..color = color.withValues(alpha: turned);
    for (var i = _slices; i > 0; i--) {
      final behind = (backUp ? -1 : 1) * _thick * i / _slices;
      canvas
        ..save()
        ..transform((Matrix4.identity()..translateByDouble(0, 0, behind, 1)).storage)
        ..drawPath(shape, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.turned != turned || old.backUp != backUp || old.color != color || old.stub != stub;
}
