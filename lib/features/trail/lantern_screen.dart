import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../app/routes.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/phone/phone.dart';
import '../../core/phone/screen_light.dart';
import '../../core/phone/screen_turn.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import 'lantern_painter.dart';
import 'signal_view.dart';
import 'sos_button.dart';

/// The screen as a lamp, the phone's torch beside it, and the distress signal.
class LanternScreen extends ConsumerStatefulWidget {
  const LanternScreen({super.key});

  @override
  ConsumerState<LanternScreen> createState() => _LanternScreenState();
}

class _LanternScreenState extends ConsumerState<LanternScreen> with SingleTickerProviderStateMixin {
  final _swing = LampSwing();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  StreamSubscription<AccelerometerEvent>? _tilt;
  late final AppLifecycleListener _life;
  final _turnedAlong = ScreenTurn();

  double _level = .78;
  bool _red = false;
  bool _torch = false;

  /// It was asked for light and gave none.
  bool _torchFailed = false;
  bool _signals = false;

  /// They have found out how to turn the wick.
  bool _knows = false;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      // An iPhone puts its torch out when it is locked.
      onShow: () {
        if (_torch) Phone.torch(true);
      },
    );
    if (ref.read(signalWantedProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(signalWantedProvider.notifier).answered();
        _signal();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final swings = !Motion.reduced(context);
    if (swings && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
      // A lantern that has just been hung up is still moving.
      _swing.push(.7);
    } else if (!swings && _ticker.isActive) {
      _ticker.stop();
      _swing.hang();
    }
    final listens = swings && TickerMode.valuesOf(context).enabled;
    if (listens && _tilt == null) {
      _listen();
    } else if (!listens) {
      _tilt?.cancel();
      _tilt = null;
      _turnedAlong.stop();
    }
  }

  void _listen() {
    _turnedAlong.start();
    try {
      _tilt = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen(
        // Gravity itself, so the lantern hangs straight down whichever way the
        // phone is turned. Lying flat there is no down to hang towards.
        (e) {
          final push = _turnedAlong(e.x, e.y, e.z);
          _swing.rest = push.x.abs() + push.y.abs() < 2
              ? 0
              : math.atan2(-push.x, math.max(push.y, .5)).clamp(-.3, .3);
        },
        onError: (_) => _tilt?.cancel(),
        cancelOnError: true,
      );
    } on Object {
      _tilt = null;
    }
  }

  void _tick(Duration since) {
    _swing.step((since - _last).inMicroseconds / 1e6);
    _last = since;
  }

  void _turn(double by) {
    final next = (_level + by).clamp(0.0, 1.0);
    if ((next * 12).floor() != (_level * 12).floor()) Haptics.tick();
    setState(() {
      _level = next;
      _knows = true;
    });
  }

  Future<void> _toggleTorch() async {
    final want = !_torch;
    final did = await Phone.torch(want);
    if (!mounted) {
      if (did && want) unawaited(Phone.torch(false));
      return;
    }
    setState(() {
      _torchFailed = want && !did;
      _torch = want && did;
    });
  }

  Future<void> _signal() async {
    if (!await askSignal(context) || !mounted) return;
    setState(() {
      _torch = false;
      _signals = true;
    });
  }

  @override
  void dispose() {
    _turnedAlong.stop();
    _life.dispose();
    _ticker.dispose();
    _tilt?.cancel();
    _swing.dispose();
    if (_torch) Phone.torch(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = _signals || _red || _level < .5;
    return ScreenLight(
      level: _signals ? 1 : screenLevel(_level),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? TrailTheme.overScene : TrailTheme.overPale,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: AnimatedSwitcher(
            duration: Motion.settle,
            transitionBuilder: plainFade,
            child: _signals
                ? SignalView(onStop: () => setState(() => _signals = false))
                : _red
                ? ColorFiltered(key: const ValueKey('red'), colorFilter: onlyRed, child: _lamp())
                : KeyedSubtree(key: const ValueKey('white'), child: _lamp()),
          ),
        ),
      ),
    );
  }

  Widget _lamp() {
    final edge = LanternPainter.edgeAt(_level);
    final ink = edge.computeLuminance() > .12 ? const Color(0xFF1C1206) : const Color(0xFFFFE9C4);
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          slider: true,
          label: 'Brightness of the lantern',
          value: '${(_level * 100).round()} percent',
          increasedValue: '${((_level + .1).clamp(0, 1) * 100).round()} percent',
          decreasedValue: '${((_level - .1).clamp(0, 1) * 100).round()} percent',
          onIncrease: () => _turn(.1),
          onDecrease: () => _turn(-.1),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) {
              _turn(-d.delta.dy / 380);
              _swing.push(d.delta.dx * .02);
            },
            child: RepaintBoundary(
              child: CustomPaint(
                painter: LanternPainter(swing: _swing, level: _level),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: Space.pageOf(context).copyWith(top: 8, bottom: 8),
            child: Column(
              children: [
                Row(
                  children: [
                    if (Navigator.of(context).canPop())
                      RoundAction(
                        icon: Icons.arrow_back_rounded,
                        label: 'Back',
                        onScene: true,
                        onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home),
                      ),
                    const Spacer(),
                    const SosButton(),
                  ],
                ),
                const Spacer(),
                _Hint(ink: ink, knows: _knows, torchFailed: _torchFailed),
                const SizedBox(height: 14),
                _Plate(
                  torch: _torch,
                  red: _red,
                  onTorch: _toggleTorch,
                  onRed: () => setState(() {
                    _red = !_red;
                    // Red is for eyes used to the dark, and glare undoes that.
                    if (_red) _level = math.min(_level, .5);
                  }),
                  onSignal: _signal,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One line under the lamp: how to turn it up, until they have done so, or why
/// the torch stays dark.
class _Hint extends StatelessWidget {
  const _Hint({required this.ink, required this.knows, required this.torchFailed});

  final Color ink;
  final bool knows, torchFailed;

  @override
  Widget build(BuildContext context) {
    final words = torchFailed
        ? 'This phone’s torch does not answer. The screen still gives light.'
        : knows
        ? ''
        : 'Drag up for more light, down for less';
    return Semantics(
      liveRegion: torchFailed,
      child: AnimatedSwitcher(
        duration: Motion.settle,
        transitionBuilder: plainFade,
        child: Text(
          words,
          key: ValueKey(words),
          textAlign: TextAlign.center,
          style: Type.label.tint(ink),
        ),
      ),
    );
  }
}

/// The three other lights, as big as a glove.
class _Plate extends StatelessWidget {
  const _Plate({
    required this.torch,
    required this.red,
    required this.onTorch,
    required this.onRed,
    required this.onSignal,
  });

  final bool torch, red;
  final VoidCallback onTorch, onRed, onSignal;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: const Color(0xF20E1A22),
      borderRadius: BorderRadius.circular(20),
    ),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Row(
        children: [
          _Light(
            label: 'Torch',
            hint: torch ? 'Torch, on' : 'Torch, off',
            icon: torch ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
            isOn: torch,
            onTap: onTorch,
          ),
          _Light(
            label: 'Red light',
            hint: red ? 'Red light, on' : 'Red light, off. Keeps your eyes used to the dark',
            icon: Icons.nightlight_rounded,
            isOn: red,
            onTap: onRed,
          ),
          _Light(
            label: 'Distress',
            hint: 'Distress signal. Explains itself before it starts',
            icon: Icons.flare_rounded,
            isOn: false,
            onTap: onSignal,
          ),
        ],
      ),
    ),
  );
}

class _Light extends StatelessWidget {
  const _Light({
    required this.label,
    required this.hint,
    required this.icon,
    required this.isOn,
    required this.onTap,
  });

  final String label, hint;
  final IconData icon;
  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = isOn ? const Color(0xFF0E1A22) : Colors.white;
    return Expanded(
      child: Pressable(
        onTap: onTap,
        depth: .05,
        label: hint,
        focusRadius: BorderRadius.circular(15),
        child: AnimatedContainer(
          duration: Motion.base,
          constraints: const BoxConstraints(minHeight: 68),
          decoration: BoxDecoration(
            color: isOn ? Colors.white : const Color(0x00FFFFFF),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 28, color: ink),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Type.smallStrong.tint(ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
