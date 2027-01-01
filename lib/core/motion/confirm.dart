import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import '../theme/type.dart';
import 'fade.dart';
import 'motion.dart';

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
      button: true,
      enabled: widget.enabled,
      label: widget.label.replaceFirst('Slide to', 'Double tap to'),
      onTap: widget.enabled ? _commit : null,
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
            return GestureDetector(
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

/// Hold to fire, with a ring that fills while you hold. Letting go early
/// cancels. Used where an accident would worry people: SOS.
class HoldToConfirm extends StatefulWidget {
  const HoldToConfirm({
    required this.onConfirmed,
    required this.child,
    this.hold = const Duration(seconds: 3),
    this.size = 232,
    this.semanticsLabel = 'Hold for three seconds',
    super.key,
  });

  final VoidCallback onConfirmed;
  final Widget child;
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
  );
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  int _beat = 0;

  /// A hand may shake, but a finger that travels is scrolling the page, and the
  /// page takes the ring along under it.
  static const _reach = 48.0;
  Offset _from = Offset.zero;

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
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          Haptics.strike();
          widget.onConfirmed();
          _fill.value = 0;
        }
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
      // Screen readers have their own confirmation rhythm, so a double tap is enough.
      onTap: widget.onConfirmed,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (finger) {
          _from = finger.position;
          _fill.forward();
        },
        onPointerMove: (finger) {
          if ((finger.position - _from).distance > _reach) _fill.reverse();
        },
        onPointerUp: (_) => _fill.reverse(),
        onPointerCancel: (_) => _fill.reverse(),
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([_fill, _pulse]),
            builder: (context, child) => CustomPaint(
              painter: _HoldRing(
                fill: _fill.value,
                pulse: _pulse.value,
                color: c.danger,
                track: c.dangerWash,
              ),
              child: Transform.scale(scale: 1 - .05 * _fill.value, child: child),
            ),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}

class _HoldRing extends CustomPainter {
  _HoldRing({required this.fill, required this.pulse, required this.color, required this.track});

  final double fill;
  final double pulse;
  final Color color;
  final Color track;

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
    canvas
      ..drawCircle(c, r * .72, Paint()..color = color)
      ..drawCircle(c, ring, pen..color = track);
    if (fill > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: ring),
        -math.pi / 2,
        math.pi * 2 * fill,
        false,
        pen..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_HoldRing old) =>
      old.fill != fill || old.pulse != pulse || old.color != color || old.track != track;
}
