import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/position_source.dart';
import '../../data/store/clock.dart';
import '../../data/weather/sun_times.dart';
import 'calibrate_sheet.dart';
import 'compass_maths.dart';
import 'horizon_painter.dart';
import 'panorama.dart';
import 'sos_button.dart';
import 'trail_plan.dart';
import 'trail_scene.dart';

/// Which way is which, without a network. The horizon turns with you.
class CompassScreen extends ConsumerStatefulWidget {
  const CompassScreen({super.key});

  @override
  ConsumerState<CompassScreen> createState() => _CompassScreenState();
}

class _CompassScreenState extends ConsumerState<CompassScreen> with SingleTickerProviderStateMixin {
  final _steady = SteadyHeading();

  /// For the painter, every frame it moves.
  final _heading = ValueNotifier<double?>(null);

  /// For the figures, whenever a whole degree has gone by.
  final _degrees = ValueNotifier<int?>(null);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  StreamSubscription<CompassReading>? _readings;
  Timer? _patience;
  CompassReading? _latest;
  bool _disturbed = false;
  bool _isMissing = false;
  bool _wasOn = false;

  Fix? _fix;
  Panorama? _land;
  Size _landFor = Size.zero;

  static const _close = 4.0;

  @override
  void initState() {
    super.initState();
    _find();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = TickerMode.valuesOf(context).enabled;
    if (on && _readings == null) {
      _listen();
      if (!_ticker.isActive) _ticker.start();
    } else if (!on) {
      _patience?.cancel();
      _readings?.cancel();
      _readings = null;
    }
  }

  void _listen() {
    _readings = ref.read(compassProvider)().listen(_hear, onError: (_) => _miss());
    _patience = Timer(const Duration(seconds: 3), _miss);
  }

  void _retry() {
    _patience?.cancel();
    _readings?.cancel();
    setState(() => _isMissing = false);
    _listen();
  }

  void _hear(CompassReading reading) {
    _latest = reading;
    _patience?.cancel();
    if (_isMissing || reading.isDisturbed != _disturbed) {
      setState(() {
        _isMissing = false;
        _disturbed = reading.isDisturbed;
      });
    }
  }

  /// No compass in this phone, or none that answers.
  void _miss() {
    if (mounted && _latest == null && !_isMissing) setState(() => _isMissing = true);
  }

  void _tick(Duration since) {
    final dt = math.min(.1, (since - _last).inMicroseconds / 1e6);
    _last = since;
    final reading = _latest;
    if (reading == null) return;
    final next = _steady.follow(reading.heading, 1 - math.exp(-dt * 8));
    if (_heading.value == null || (next - _heading.value!).abs() > .05) _heading.value = next;
    final whole = wholeDegrees(next);
    if (whole == _degrees.value) return;
    final before = _degrees.value;
    _degrees.value = whole;
    // A notch at each of the eight directions, as a good dial has.
    if (before != null && Bearing.of(before * 1.0) != Bearing.of(whole * 1.0)) Haptics.tick();
    final bearing = ref.read(bearingProvider);
    final isOn = bearing != null && turnTo(next, bearing).abs() <= _close;
    if (isOn != _wasOn) {
      if (isOn) Haptics.land();
      setState(() => _wasOn = isOn);
    }
  }

  /// A position only says where the sun goes, so it is not asked for unasked.
  Future<void> _find({bool ask = false}) async {
    final live = ref.read(myLiveTrekProvider);
    final gps = ref.read(positionSourceProvider);
    final walked = live.isOn && !live.simulated ? live.fix : null;
    final fix = walked ?? await gps.current(ask: ask);
    if (!mounted) return;
    setState(() {
      _fix = fix ?? _fix;
    });
    if (ask && fix == null) {
      showToast(context, 'No position found. Allow location for this app and try again outside.');
    }
  }

  void _lock() {
    final now = _heading.value;
    if (now == null) return;
    Haptics.strike();
    ref.read(bearingProvider.notifier).lock(wholeDegrees(now).toDouble());
    setState(() => _wasOn = true);
  }

  void _release() {
    Haptics.tap();
    ref.read(bearingProvider.notifier).release();
    setState(() => _wasOn = false);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _patience?.cancel();
    _readings?.cancel();
    _heading.dispose();
    _degrees.dispose();
    _land?.dispose();
    super.dispose();
  }

  /// Today's sun for where they are, else for the trek the trail tab is on.
  ({SunMarks marks, String? of})? _sun(DateTime now) {
    final trek = ref.watch(trailOfferProvider.select((offer) => offer?.trek));
    final lat = _fix?.lat ?? trek?.base.lat;
    final lng = _fix?.lng ?? trek?.base.lng;
    if (lat == null || lng == null) return null;
    final sun = SunTimes.at(lat, lng, now);
    return (
      marks: (
        rise: sun.sunriseAzimuth,
        riseAt: Format.time(sun.sunrise),
        set: sun.sunsetAzimuth,
        setAt: Format.time(sun.sunset),
      ),
      of: _fix == null ? trek?.base.name : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final light = Light.at(now.hour + now.minute / 60);
    final bearing = ref.watch(bearingProvider);
    final sun = _sun(now);
    final white = light.wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(EmptyState.quiet, now.hour + now.minute / 60),
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = box.biggest;
                  final top = MediaQuery.paddingOf(context).top;
                  final isShort = size.height < 560;
                  final horizon = top + (size.height - top) * (isShort ? .5 : .54);
                  if (_landFor != size) {
                    _landFor = size;
                    _land?.dispose();
                    _land = Panorama(
                      width: size.width * 360 / HorizonPainter.fov,
                      height: isShort ? 46 : 92,
                    );
                  }
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ExcludeSemantics(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: HorizonPainter(
                              heading: _heading,
                              land: _land!,
                              light: light,
                              c: context.palette,
                              sun: sun?.marks,
                              bearing: bearing,
                              isOn: _wasOn,
                              isStill: _isMissing,
                              horizon: horizon,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: top + 8,
                        left: Space.gutter,
                        right: Space.gutter,
                        child: Row(
                          children: [
                            if (Navigator.of(context).canPop())
                              RoundAction(
                                icon: Icons.arrow_back_rounded,
                                label: 'Back',
                                onScene: true,
                                onPressed: () =>
                                    context.canPop() ? context.pop() : context.go(Routes.home),
                              ),
                            const Spacer(),
                            const SosButton(),
                          ],
                        ),
                      ),
                      Positioned(
                        top: top + (isShort ? 2 : 44),
                        left: 84,
                        right: 84,
                        child: _isMissing
                            ? Padding(
                                padding: EdgeInsets.only(top: isShort ? 14 : 40),
                                child: Text(
                                  'No compass answers',
                                  textAlign: TextAlign.center,
                                  textScaler: MediaQuery.textScalerOf(context)
                                      .clamp(maxScaleFactor: 1.15),
                                  style: Type.title.tint(ink),
                                ),
                              )
                            : _Figures(
                                degrees: _degrees,
                                bearing: bearing,
                                isOn: _wasOn,
                                ink: ink,
                                size: isShort ? 50 : 88,
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
            _Foot(
              isMissing: _isMissing,
              isDisturbed: _disturbed,
              bearing: bearing,
              sunOf: sun?.of,
              canAskSun: sun == null,
              onAskSun: () => _find(ask: true),
              onLock: _lock,
              onRelease: _release,
              onRetry: _retry,
              ready: _degrees,
            ),
          ],
        ),
      ),
    );
  }
}

/// The heading, and under it its name or, with a direction locked, how far off
/// they are.
class _Figures extends StatelessWidget {
  const _Figures({
    required this.degrees,
    required this.bearing,
    required this.isOn,
    required this.ink,
    required this.size,
  });

  final ValueNotifier<int?> degrees;
  final double? bearing;
  final bool isOn;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: degrees,
    builder: (context, degrees, _) {
      if (degrees == null) {
        return Padding(
          padding: const EdgeInsets.only(top: 30),
          child: Text('Finding north', textAlign: TextAlign.center, style: Type.title.tint(ink)),
        );
      }
      final place = Bearing.of(degrees.toDouble());
      final off = bearing == null ? null : turnTo(degrees.toDouble(), bearing!).round();
      final words = off == null
          ? place.label
          : isOn
          ? 'On course'
          : off > 0
          ? '${off.abs()}° to the right'
          : '${off.abs()}° to the left';
      return Semantics(
        label: 'Heading $degrees degrees, $words',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                '$degrees°',
                textScaler: TextScaler.noScaling,
                style: Type.figure(size, weight: 700).tint(ink),
              ),
              Row(
                children: [
                  if (off != null && !isOn && off < 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Icon(Icons.turn_left_rounded, size: 24, color: ink),
                    ),
                  Text(
                    words,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                    style: Type.title.tint(ink),
                  ),
                  if (off != null && !isOn && off > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: Icon(Icons.turn_right_rounded, size: 24, color: ink),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// What the compass can be trusted with, and the button that keeps a direction.
class _Foot extends StatelessWidget {
  const _Foot({
    required this.isMissing,
    required this.isDisturbed,
    required this.bearing,
    required this.sunOf,
    required this.canAskSun,
    required this.onAskSun,
    required this.onLock,
    required this.onRelease,
    required this.onRetry,
    required this.ready,
  });

  final bool isMissing, isDisturbed, canAskSun;
  final double? bearing;

  /// The place the sun is worked out for, when it is not where they stand.
  final String? sunOf;
  final VoidCallback onAskSun, onLock, onRelease, onRetry;
  final ValueNotifier<int?> ready;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final locked = bearing;
    final words = isMissing
        ? canAskSun
              ? 'This phone has none, or it is asleep. The sun can stand in for it, once the app '
                    'knows where you are.'
              : 'When the sun rises or sets, turn the phone until the sun on the ring is in line '
                    'with the real one. N then points north.'
        : isDisturbed
        ? 'Something magnetic is close. Do not trust this until it is gone.'
        : locked != null
        ? 'Locked on ${wholeDegrees(locked)}°. The way back is ${wholeDegrees(locked + 180)}°.'
        : 'Magnetic north. The skyline is a drawing'
              '${sunOf == null ? '.' : ', the sun is that of $sunOf.'}';
    return ColoredBox(
      color: c.ground,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, 14),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.35,
              child: Row(
                children: [
                  if (isMissing || isDisturbed) ...[
                    Icon(Icons.error_outline_rounded, size: 24, color: c.warn),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Semantics(
                      liveRegion: isMissing || isDisturbed,
                      child: Text(
                        words,
                        style: isMissing || isDisturbed
                            ? Type.smallStrong.ink(context)
                            : Type.small.soft(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (canAskSun)
                    RoundAction(
                      icon: Icons.wb_twilight_rounded,
                      label: 'Show where the sun rises and sets here',
                      onPressed: onAskSun,
                    )
                  else if (!isMissing)
                    RoundAction(
                      icon: Icons.all_inclusive_rounded,
                      label: 'Calibrate',
                      onPressed: () => showCalibration(context),
                    ),
                ],
              ),
            ),
          ),
          BottomDock(
            // Both buttons stand equally high, so the horizon keeps still.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: isMissing
                  ? QuietButton(
                      label: 'Ask the compass again',
                      icon: Icons.refresh_rounded,
                      expand: true,
                      onPressed: onRetry,
                    )
                  : ValueListenableBuilder(
                      valueListenable: ready,
                      builder: (_, degrees, _) => locked != null
                          ? QuietButton(
                              label: 'Let go of ${wholeDegrees(locked)}°',
                              expand: true,
                              onPressed: onRelease,
                            )
                          : SunButton(
                              label: 'Keep this direction',
                              icon: Icons.flag_rounded,
                              onPressed: degrees == null ? null : onLock,
                            ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
