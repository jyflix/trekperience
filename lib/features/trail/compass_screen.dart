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
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/position_source.dart';
import '../../data/store/clock.dart';
import '../../data/weather/sun_times.dart';
import 'compass_maths.dart';
import 'compass_sensor.dart';
import 'compass_words.dart';
import 'horizon_painter.dart';
import 'panorama.dart';
import 'sos_button.dart';
import 'trail_plan.dart';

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
  bool _settled = true;
  bool _isMissing = false;
  bool _wasOn = false;

  Fix? _fix;

  /// Waiting for the phone to say whether it may tell the position.
  bool _isAsking = false;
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
    if (_isMissing || reading.isDisturbed != _disturbed || reading.isSettled != _settled) {
      setState(() {
        _isMissing = false;
        _disturbed = reading.isDisturbed;
        _settled = reading.isSettled;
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
    if (reading == null || !reading.isSettled) return;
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
  ///
  /// Android forgets whoever asked first when it is asked again before it has
  /// answered, so a second tap has to wait.
  Future<void> _find({bool ask = false}) async {
    if (_isAsking) return;
    _isAsking = ask;
    final live = ref.read(myLiveTrekProvider);
    final gps = ref.read(positionSourceProvider);
    final walked = live.isOn && !live.simulated ? live.fix : null;
    final fix = walked ?? await gps.current(ask: ask);
    if (ask) _isAsking = false;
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
                            : CompassFigures(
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
            CompassFoot(
              isMissing: _isMissing,
              isDisturbed: _disturbed,
              isSettled: _settled,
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
