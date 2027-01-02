import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/phone/phone.dart';
import '../../core/scenery/noise.dart' show Noise, clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/catalog/safety_data.dart';
import 'distress_signal.dart';
import 'sos_button.dart';

/// Set by the SOS page before it opens the lantern: they have asked for the
/// signal already and should not have to look for it.
final signalWantedProvider = NotifierProvider<SignalWanted, bool>(SignalWanted.new);

class SignalWanted extends Notifier<bool> {
  @override
  bool build() => false;

  void ask() => state = true;

  void answered() => state = false;
}

/// What the signal means and what it does to the eyes, before anything flashes.
Future<bool> askSignal(BuildContext context) async =>
    await showTrailSheet<bool>(
      context,
      title: 'Distress signal',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(Safety.distressCall, style: Type.bodyStrong.ink(context)),
          const SizedBox(height: 10),
          Text(
            'Everybody in the mountains reads it as a call for help, so use it only for that.',
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 18),
          Panel(
            color: context.palette.sunken,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.flare_rounded, size: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'The whole screen will flash, and the torch with it. Do not look into the '
                    'light, and warn anyone beside you who reacts badly to flashes.',
                    style: Type.body.ink(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SunButton(label: 'Start the signal', onPressed: () => Navigator.of(context).pop(true)),
          const SizedBox(height: 10),
          QuietButton(
            label: 'Not now',
            expand: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    ) ??
    false;

/// The signal going out. Two minutes are one turn of the dial: six lamps down
/// its right side, and an empty left side for the minute of waiting.
class SignalView extends StatefulWidget {
  const SignalView({required this.onStop, super.key});

  final VoidCallback onStop;

  @override
  State<SignalView> createState() => _SignalViewState();
}

class _SignalViewState extends State<SignalView> with SingleTickerProviderStateMixin {
  /// Every frame, for the painters.
  final _since = ValueNotifier(Duration.zero);

  /// Once a second or so, for the words.
  final _beat = ValueNotifier(SignalBeat.at(Duration.zero));
  late final Ticker _ticker;
  late final AppLifecycleListener _life;
  bool _torchOn = false;

  /// Null until the torch has been asked once.
  bool? _hasTorch;

  /// The phone is locked, or another app is in front.
  bool _isAway = false;
  bool _isOver = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _flash(true);
    _life = AppLifecycleListener(
      onHide: () {
        _isAway = true;
        _goDark();
      },
      onShow: () => _isAway = false,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) _goDark();
  }

  /// Behind another page, and with the phone locked, the beat stands still. The
  /// torch must not go on shining through it and empty the battery.
  void _goDark() {
    if (_torchOn) _flash(false);
  }

  /// Out at once. The view goes on fading for a moment, and by then they may have
  /// switched on the torch for themselves.
  void _stop() {
    _ticker.stop();
    _goDark();
    setState(() => _isOver = true);
    widget.onStop();
  }

  void _tick(Duration since) {
    // One frame is still on its way when the phone gets locked. It would light
    // the torch again, and no other would come to put it out.
    if (_isAway) return;
    _since.value = since;
    final beat = SignalBeat.at(since), was = _beat.value;
    if (beat.isLit != _torchOn) _flash(beat.isLit);
    if (beat.flash != was.flash || beat.secondsLeft != was.secondsLeft || beat.isLit != was.isLit) {
      _beat.value = beat;
    }
  }

  Future<void> _flash(bool on) async {
    _torchOn = on;
    if (on) Haptics.land();
    if (_hasTorch == false) return;
    final did = await Phone.torch(on);
    if (!mounted || !on) return;
    if (did != _hasTorch) setState(() => _hasTorch = did);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _life.dispose();
    if (_torchOn) Phone.torch(false);
    _since.dispose();
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = Motion.reduced(context);
    final short = MediaQuery.sizeOf(context).height < 700;
    final view = Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: CustomPaint(painter: _RidgesPainter())),
        RepaintBoundary(
          child: CustomPaint(
            painter: _LightPainter(since: _since, still: still),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: Space.pageOf(context).copyWith(top: 8, bottom: 16),
            child: Column(
              children: [
                const Align(alignment: Alignment.centerRight, child: SosButton()),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Padding(
                        padding: EdgeInsets.all(short ? 4 : 22),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(child: CustomPaint(painter: _DialPainter(_since))),
                            ValueListenableBuilder(
                              valueListenable: _beat,
                              builder: (_, beat, _) => _Count(beat),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _Words(beat: _beat, hasTorch: _hasTorch, isShort: short),
                const SizedBox(height: 14),
                SunButton(label: 'Stop the signal', icon: Icons.stop_rounded, onPressed: _stop),
              ],
            ),
          ),
        ),
      ],
    );
    return PopScope(
      // Back first puts the signal out, then leaves.
      canPop: _isOver,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _stop();
      },
      child: view,
    );
  }
}

const _night = Color(0xFF050A12), _snow = Color(0xFFF4F8FB);

Color _inkFor(SignalBeat beat) => beat.isLit ? const Color(0xFF0E1D26) : _snow;

class _Count extends StatelessWidget {
  const _Count(this.beat);

  final SignalBeat beat;

  @override
  Widget build(BuildContext context) {
    final ink = _inkFor(beat);
    return FractionallySizedBox(
      widthFactor: .6,
      heightFactor: .56,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Semantics(
          liveRegion: true,
          label: beat.isPause ? 'Waiting for an answer' : 'Flash ${beat.flash} of six',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                beat.isPause ? '${beat.secondsLeft}' : '${beat.flash}',
                textScaler: TextScaler.noScaling,
                style: Type.figure(112, weight: 700).tint(ink),
              ),
              Text(
                beat.isPause ? 'seconds to wait' : 'of 6 flashes',
                textScaler: TextScaler.noScaling,
                style: Type.heading.tint(ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On a plate of its own, so that the words stay readable through every flash.
class _Words extends StatelessWidget {
  const _Words({required this.beat, required this.hasTorch, required this.isShort});

  final ValueNotifier<SignalBeat> beat;
  final bool? hasTorch;

  /// The dial needs the room more than the last line does.
  final bool isShort;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: isShort ? 1 : 1.3,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 15),
      decoration: const BoxDecoration(color: Color(0xFF15212E), borderRadius: Corners.cardAll),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder(
            valueListenable: beat,
            builder: (_, beat, _) => Text(
              beat.isPause
                  ? 'Look for an answer'
                  : beat.isLit
                  ? 'Flash'
                  : beat.flash == SignalBeat.flashes
                  ? 'That was the sixth'
                  : 'Next flash in ${beat.secondsLeft}',
              style: Type.title.tint(_snow),
            ),
          ),
          const SizedBox(height: 4),
          Text(Safety.distressReply, style: Type.body.tint(const Color(0xFFC4D2DC))),
          const SizedBox(height: 8),
          Text(
            hasTorch == false
                ? 'The torch does not answer, so only the screen flashes. Turn it towards them, '
                      'and keep this page open.'
                : 'Torch and screen flash together. Hold either towards them, and keep this page '
                      'open.',
            style: Type.small.tint(const Color(0xFFC4D2DC)),
          ),
        ],
      ),
    ),
  );
}

/// The dial: six lamps in the first minute, nothing in the second, and a light
/// that goes round.
class _DialPainter extends CustomPainter {
  _DialPainter(this.since) : super(repaint: since);

  final ValueNotifier<Duration> since;

  @override
  void paint(Canvas canvas, Size size) {
    final beat = SignalBeat.at(since.value);
    final ink = Color.lerp(_snow, const Color(0xFF0E1D26), beat.glow)!;
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 16;
    final ring = Rect.fromCircle(center: centre, radius: radius);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawCircle(
        centre,
        radius,
        pen
          ..strokeWidth = 2.5
          ..color = ink.withValues(alpha: .22),
      )
      ..drawArc(
        ring,
        -math.pi / 2,
        beat.turn * 2 * math.pi,
        false,
        pen
          ..strokeWidth = 4.5
          ..color = ink,
      );

    Offset at(double turn) =>
        centre + Offset.fromDirection(-math.pi / 2 + turn * 2 * math.pi, radius);
    for (var i = 0; i < SignalBeat.flashes; i++) {
      final spot = at(i / 12);
      final gone = beat.isPause || beat.flash! > i;
      final now = beat.flash == i + 1 ? beat.glow : 0.0;
      if (gone) {
        canvas.drawCircle(spot, 13, Paint()..color = Color.lerp(_night, Colors.white, beat.glow)!);
      }
      canvas.drawCircle(
        spot,
        lerp(9, 13, now),
        Paint()
          ..color = gone
              ? const Color(0xFFFFC426)
              : Color.lerp(const Color(0xFF55616E), const Color(0xFFC2C6CA), beat.glow)!,
      );
      if (gone) {
        canvas.drawCircle(spot, lerp(3.4, 6, now), Paint()..color = const Color(0xFF1C1500));
      }
    }
    canvas.drawCircle(at(beat.turn), 6, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.since != since;
}

/// The valley at night. It never changes, so it is drawn once.
class _RidgesPainter extends CustomPainter {
  const _RidgesPainter();

  static const _ridges = [
    (base: .58, rise: .2, seed: 11, color: Color(0xFF16273C)),
    (base: .68, rise: .13, seed: 23, color: Color(0xFF101E2F)),
    (base: .78, rise: .09, seed: 5, color: Color(0xFF0A1521)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _night);
    for (final ridge in _ridges) {
      final noise = Noise(ridge.seed);
      final line = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width + 3; x += 3) {
        final peak = 1 - (noise.layered(x / size.width * 3.2) * 2 - 1).abs();
        line.lineTo(x, size.height * (ridge.base - ridge.rise * peak * peak));
      }
      canvas.drawPath(
        line
          ..lineTo(size.width, size.height)
          ..close(),
        Paint()..color = ridge.color,
      );
    }
  }

  @override
  bool shouldRepaint(_RidgesPainter old) => false;
}

/// Each flash lights the whole valley, then runs out over the ridges as a ring,
/// to whoever is on the other side.
class _LightPainter extends CustomPainter {
  _LightPainter({required this.since, required this.still}) : super(repaint: since);

  final ValueNotifier<Duration> since;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final beat = SignalBeat.at(since.value);
    final page = Offset.zero & size;
    final past = since.value.inMilliseconds % SignalBeat.every.inMilliseconds / 1000;
    if (!still && !beat.isPause && past < 6) {
      // The light on its way out, brightest at its edge.
      final t = clamp01((past - .9) / 5.1);
      final reach = size.longestSide * 1.2 * Motion.ascend.transform(t) + 1;
      final light = const Color(0xFFFFE9B8).withValues(alpha: .42 * (1 - t));
      canvas.drawRect(
        page,
        Paint()
          ..shader =
              RadialGradient(
                colors: [light.withValues(alpha: 0), light, light.withValues(alpha: 0)],
                stops: const [.55, .93, 1],
              ).createShader(
                Rect.fromCircle(center: Offset(size.width / 2, size.height * .62), radius: reach),
              ),
      );
    }
    if (beat.glow > 0) {
      canvas.drawRect(page, Paint()..color = Colors.white.withValues(alpha: beat.glow));
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.since != since || old.still != still;
}
