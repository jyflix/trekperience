import 'dart:math' as math;

import 'package:flutter/gestures.dart' show EagerGestureRecognizer;
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import '../theme/type.dart';
import 'fade.dart';
import 'motion.dart';
import 'second_tap.dart';

/// Slide up the ridge to commit. For things that cost money or cannot be
/// undone by a stray tap. Screen readers get a plain button.
///
/// The track grows with its words, and at either end of the way the thumb
/// stands beside them, never on them.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    required this.label,
    required this.onConfirmed,
    this.doneLabel = 'Done',
    this.enabled = true,
    super.key,
  });

  final String label;
  final String doneLabel;
  final bool enabled;

  /// Runs once the thumb reaches the summit. If it throws or returns false the
  /// thumb slides back down.
  final Future<bool> Function() onConfirmed;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> with TickerProviderStateMixin {
  late final _pull = AnimationController.unbounded(vsync: this, value: 0);
  late final _hint = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _busy = false, _done = false;
  int _lastTick = 0;

  /// The finger was taken away, because the sheet is closed or a call comes in.
  /// That ends the drag as well, and has not said yes. (Two fingers on a trackpad
  /// are never lifted, as far as Flutter tells.)
  bool _isTaken = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _hint.stop() : _hint.repeat();
  }

  @override
  void dispose() {
    _pull.dispose();
    _hint.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SlideToConfirm old) {
    super.didUpdateWidget(old);
    // No longer possible, and the thumb is on its way: nobody will let go of it.
    if (old.enabled && !widget.enabled && !_busy && !_done && _pull.value > 0) _fall(0);
  }

  Future<void> _commit() async {
    if (_busy || _done || !widget.enabled) return;
    setState(() => _busy = true);
    Haptics.strike();
    _pull.animateTo(1, duration: Motion.quick, curve: Curves.easeOut);
    var ok = false;
    try {
      ok = await widget.onConfirmed();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _done = ok;
        });
        if (!ok) _fall(0);
      }
    }
  }

  void _fall(double velocity) =>
      _pull.animateWith(SpringSimulation(Motion.give, _pull.value, 0, velocity));

  static final _style = Type.label;

  Size _measure(BuildContext context, String words, double room) {
    final painter = TextPainter(
      text: TextSpan(text: words, style: DefaultTextStyle.of(context).style.merge(_style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textAlign: TextAlign.center,
    )..layout(maxWidth: math.max(0, room));
    final size = painter.size;
    painter.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      button: !_done,
      enabled: _done ? null : widget.enabled,
      liveRegion: _done,
      label: _done ? widget.doneLabel : widget.label.replaceFirst('Slide to', 'Double tap to'),
      onTap: widget.enabled && !_done ? _commit : null,
      excludeSemantics: true,
      child: Opacity(
        opacity: widget.enabled ? 1 : .45,
        child: LayoutBuilder(
          builder: (context, box) {
            const thumb = 64.0;
            final run = box.maxWidth - thumb;
            final words = _done ? widget.doneLabel : widget.label;
            // In the middle of the track when there is room for that, and in
            // the part the thumb leaves free when there is not.
            const clear = thumb + 6, edge = 16.0;
            final wide = _measure(context, words, double.infinity).width;
            final beside = wide > box.maxWidth - 2 * clear
                ? EdgeInsets.only(left: _done ? edge : clear, right: _done ? clear : edge)
                : const EdgeInsets.symmetric(horizontal: clear);
            final tall = _measure(context, words, box.maxWidth - beside.horizontal).height;
            final track = GestureDetector(
              onHorizontalDragUpdate: !widget.enabled || _busy || _done
                  ? null
                  : (d) {
                      _pull.value = (_pull.value + d.primaryDelta! / run).clamp(0.0, 1.0);
                      final tick = (_pull.value * 8).floor();
                      if (tick != _lastTick) {
                        _lastTick = tick;
                        Haptics.tick();
                      }
                    },
              onHorizontalDragEnd: !widget.enabled || _busy || _done
                  ? null
                  : (d) {
                      if (_isTaken) return _fall(0);
                      final v = (d.primaryVelocity ?? 0) / run;
                      _pull.value > .82 || (_pull.value > .5 && v > 2.4) ? _commit() : _fall(v);
                    },
              child: SizedBox(
                height: math.max(thumb, tall + 2 * 12),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pull, _hint]),
                  builder: (context, _) {
                    final t = _pull.value.clamp(0.0, 1.0);
                    return CustomPaint(
                      painter: _RidgeTrack(t: t, glint: _hint.value, thumb: thumb, colors: c),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: AnimatedSwitcher(
                              duration: Motion.base,
                              transitionBuilder: plainFade,
                              child: Padding(
                                key: ValueKey(_done),
                                padding: beside,
                                child: Center(
                                  child: Text(
                                    words,
                                    textAlign: TextAlign.center,
                                    style: _style.tint(
                                      Color.lerp(
                                        c.ink,
                                        c.onSun,
                                        t,
                                      )!.withValues(alpha: _done ? 1 : 1 - t * .75),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: run * t,
                            top: 0,
                            bottom: 0,
                            child: _Thumb(width: thumb, busy: _busy, done: _done, lean: t),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
            return SecondTap.held(
              child: Listener(
                onPointerDown: (_) => _isTaken = false,
                onPointerPanZoomStart: (_) => _isTaken = false,
                onPointerCancel: (_) => _isTaken = true,
                child: track,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.width, required this.busy, required this.done, required this.lean});

  final double width;
  final bool busy;
  final bool done;
  final double lean;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      width: width,
      padding: const EdgeInsets.all(5),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(18)),
        child: Center(
          child: busy
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.6, color: c.sun),
                )
              : Transform.rotate(
                  angle: -.35 * math.sin(lean * math.pi),
                  child: Icon(
                    done ? Icons.check_rounded : Icons.hiking_rounded,
                    color: c.sun,
                    size: 28,
                  ),
                ),
        ),
      ),
    );
  }
}

class _RidgeTrack extends CustomPainter {
  _RidgeTrack({required this.t, required this.glint, required this.thumb, required this.colors});

  final double t;
  final double glint;

  /// How wide the thumb is.
  final double thumb;
  final Palette colors;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22));
    canvas
      ..drawRRect(r, Paint()..color = colors.sunken)
      ..save()
      ..clipRRect(r);

    // A small range climbs towards the far end.
    Path range(double lift, int seed) {
      final p = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 24; i++) {
        final u = i / 24;
        final h =
            (.10 + .56 * u * u + .11 * math.sin(i * 1.9 + seed) * (.4 + u)) * size.height * lift;
        p.lineTo(u * size.width, size.height - h);
      }
      return p
        ..lineTo(size.width, size.height)
        ..close();
    }

    canvas
      ..drawPath(range(1.05, 1), Paint()..color = colors.line.withValues(alpha: .7))
      ..drawPath(range(.74, 4), Paint()..color = colors.line);

    final edge = thumb + (size.width - thumb) * t;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, t <= 0 ? 0 : edge - 8, size.height),
      Paint()..color = colors.sun,
    );

    // Glint: an unhurried invitation from left to right.
    final x = (glint * 1.7 - .35) * size.width;
    if (x > edge && t < .05) {
      canvas.drawRect(
        Rect.fromLTWH(x - 60, 0, 120, size.height),
        Paint()
          ..shader = LinearGradient(
            colors: [
              colors.surface.withValues(alpha: 0),
              colors.surface.withValues(alpha: .55),
              colors.surface.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTWH(x - 60, 0, 120, size.height)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RidgeTrack old) => old.t != t || old.glint != glint || old.colors != colors;
}

/// How a hold is going: it has begun, it was given up, or it went off.
enum Hold { begun, givenUp, done }

/// Hold to fire, with a ring that fills while you hold. Letting go early
/// cancels. Used where an accident would worry people: SOS.
///
/// It is made for cold hands in gloves. A finger may slide about on the ring, a
/// second one or a palm may come and go, and the page does not scroll away from
/// under it.
class HoldToConfirm extends StatefulWidget {
  const HoldToConfirm({
    required this.onConfirmed,
    required this.builder,
    required this.onAsked,
    this.onHold,
    this.hold = const Duration(seconds: 3),
    this.size = 232,
    this.semanticsLabel = 'Hold for three seconds',
    super.key,
  });

  final VoidCallback onConfirmed;

  /// A double tap with a screen reader, which cannot hold. It is also how
  /// people find out what a button does, so this should ask once more.
  final VoidCallback onAsked;

  /// What stands in the ring. Gets how much of the hold is done, from 0 to 1,
  /// and null while nobody holds it.
  final Widget Function(BuildContext context, double? held) builder;

  /// For words beside the ring. They must say what the ring does, so nothing
  /// else may keep time for them.
  final ValueChanged<Hold>? onHold;
  final Duration hold;
  final double size;
  final String semanticsLabel;

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm> with TickerProviderStateMixin {
  late final _fill = AnimationController(
    vsync: this,
    duration: widget.hold,
    reverseDuration: Motion.settle,
    // Three seconds are a lock, not a movement. A phone that plays no
    // animations would run through them in a moment.
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  int _beat = 0;

  /// The fingers on the ring, by their pointers.
  final _fingers = <int>{};
  bool _isHeld = false;

  /// How far outside the ring a finger still counts.
  static const _slack = 28.0;

  void _touch(PointerDownEvent finger) {
    _fingers.add(finger.pointer);
    if (_fingers.length > 1) return;
    setState(() => _isHeld = true);
    widget.onHold?.call(Hold.begun);
    _fill.forward(from: 0);
  }

  void _slide(PointerMoveEvent finger) {
    final reach = widget.size / 2 + _slack;
    final middle = Offset(widget.size / 2, widget.size / 2);
    if ((finger.localPosition - middle).distance > reach) _lift(finger);
  }

  void _lift(PointerEvent finger) {
    // The page may have gone from under it.
    if (!mounted) return;
    if (!_fingers.remove(finger.pointer) || _fingers.isNotEmpty || !_isHeld) return;
    setState(() => _isHeld = false);
    _fill.reverse();
    widget.onHold?.call(Hold.givenUp);
  }

  void _goOff() {
    Haptics.strike();
    setState(() => _isHeld = false);
    _fill.value = 0;
    widget.onHold?.call(Hold.done);
    widget.onConfirmed();
  }

  @override
  void initState() {
    super.initState();
    _fill
      ..addListener(() {
        // Beats come faster as the ring closes.
        final beat = (math.pow(_fill.value, 1.5) * 14).floor();
        if (beat != _beat) {
          if (beat > _beat) _fill.value > .6 ? Haptics.land() : Haptics.tap();
          _beat = beat;
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _goOff();
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _pulse.stop() : _pulse.repeat();
  }

  @override
  void dispose() {
    _fill.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      onTap: widget.onAsked,
      excludeSemantics: true,
      child: SecondTap.held(
        child: Listener(
          onPointerDown: _touch,
          onPointerMove: _slide,
          onPointerUp: _lift,
          onPointerCancel: _lift,
          // Takes the finger at once, so that the page below cannot scroll.
          child: RawGestureDetector(
            gestures: {
              EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
            },
            child: SizedBox.square(
              dimension: widget.size,
              child: AnimatedBuilder(
                animation: Listenable.merge([_fill, _pulse]),
                builder: (context, _) => CustomPaint(
                  painter: _HoldRing(
                    fill: _fill.value,
                    pulse: _pulse.value,
                    color: Palette.sos,
                    track: c.dangerWash,
                    rim: c.night ? c.danger : null,
                  ),
                  child: Transform.scale(
                    scale: 1 - .05 * _fill.value,
                    child: Center(child: widget.builder(context, _isHeld ? _fill.value : null)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldRing extends CustomPainter {
  _HoldRing({
    required this.fill,
    required this.pulse,
    required this.color,
    required this.track,
    this.rim,
  });

  final double fill;
  final double pulse;
  final Color color;
  final Color track;

  /// A thin light edge that sets the red apart from a dark page.
  final Color? rim;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    for (var i = 0; i < 2; i++) {
      final t = (pulse + i / 2) % 1;
      canvas.drawCircle(
        c,
        r * (.70 + .30 * t),
        Paint()..color = color.withValues(alpha: .16 * (1 - t) * (1 - fill)),
      );
    }
    final ring = r * .80;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .085
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r * .72, Paint()..color = color);
    if (rim case final rim?) {
      canvas.drawCircle(
        c,
        r * .72,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = rim,
      );
    }
    canvas.drawCircle(c, ring, pen..color = track);
    if (fill > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: ring),
        -math.pi / 2,
        math.pi * 2 * fill,
        false,
        pen..color = rim ?? color,
      );
    }
  }

  @override
  bool shouldRepaint(_HoldRing old) =>
      old.fill != fill ||
      old.pulse != pulse ||
      old.color != color ||
      old.track != track ||
      old.rim != rim;
}
