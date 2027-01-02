import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_picker.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/quick_taps.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/theme.dart';
import '../../core/ui/layout.dart';
import '../../data/store/clock.dart';
import '../../domain/dates.dart';
import '../../domain/domain.dart';
import '../../domain/sky/sights.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/turn.dart';
import 'figure_painter.dart';
import 'land_painter.dart';
import 'phone_pointer.dart';
import 'sight_card.dart';
import 'sky_camp.dart';
import 'sky_dock.dart';
import 'sky_map.dart';
import 'sky_motion.dart';
import 'skyline.dart';
import 'star_painter.dart';
import 'twinkle_layer.dart';
import 'whats_up_sheet.dart';

/// The night sky over a camp, with the names it has in India.
///
/// It is dark in both themes, sheets included: eyes that have got used to the
/// night lose it again to one white page.
class SkyScreen extends ConsumerStatefulWidget {
  const SkyScreen({this.trekId, super.key});

  /// Whose camp to look up from. Null for the trek they are on or plan next.
  final String? trekId;

  @override
  ConsumerState<SkyScreen> createState() => _SkyScreenState();
}

class _SkyScreenState extends ConsumerState<SkyScreen> with SingleTickerProviderStateMixin {
  late SkyCamp _camp;
  late SkyMotion _motion;
  late Skyline _skyline;
  late double _tentsAt;
  late final AppLifecycleListener _life;
  late final _phone = PhonePointer(onMove: _aim, onLost: _noCompass);

  /// Keeps the sky at the present while nobody has moved the time.
  Timer? _clock;

  /// The present is on the screen and runs on.
  bool _live = false;

  /// Whether the night had begun when the page was last drawn.
  bool _begun = false;
  Sight? _picked;

  /// The person asked the sky to follow the phone. The sensors themselves rest
  /// while something covers the page.
  bool _following = false;
  bool _lost = false;
  bool _inFront = true;

  DateTime get _now => ref.read(clockProvider)();

  @override
  void initState() {
    super.initState();
    _camp = SkyCamp.on(ref.read(skyTrekProvider(widget.trekId)));
    final (night, opening) = _present();
    _motion = SkyMotion(this, night, opening);
    _settle();
    _clock = Timer.periodic(const Duration(seconds: 20), (_) => _beat());
    _motion.addListener(_renameLater);
    _life = AppLifecycleListener(
      onStateChange: (state) {
        _inFront = state == AppLifecycleState.resumed;
        _sense();
        _beat();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.still = Motion.reduced(context);
    _name();
    _sense();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _phone.stop();
    _life.dispose();
    _motion.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------- the night

  /// Tonight, or the night that is under way, and the moment to open it at.
  (SkyNight, DateTime) _present() {
    final now = _now;
    final night = SkyNight.around(_camp.spot, now);
    _live = night.holds(now);
    return (night, _live ? now : night.opening);
  }

  /// Time passes: the present runs on, and the night begins or ends.
  void _beat() {
    if (!_inFront) return;
    final now = _now;
    if (_live) {
      if (_motion.night.holds(now)) {
        _motion.goTo(now);
      } else {
        _toPresent();
      }
    } else if (SkyNight.around(_camp.spot, now).holds(now) != _begun) {
      setState(() {});
    }
  }

  /// Draws the land of this camp and looks towards the best there is.
  void _settle() {
    _skyline = Skyline(_camp.scene);
    final sky = _motion.sky;
    final best = skyGuide
        .up(sky)
        // A lone star says little by itself. Open on something with a shape.
        .where((s) => s.sight.stars.isEmpty)
        .where((s) => degrees(s.way.altitude) < 72)
        .firstOrNull;
    final azimuth = best?.way.azimuth ?? 0;
    _motion.lookAt(wayTowards(azimuth, radians(34)), zoom: 1);
    _tentsAt = azimuth - radians(13);
  }

  void _toPresent() {
    final (night, opening) = _present();
    if (night.sunset.isSameDay(_motion.night.sunset)) {
      _motion.goTo(opening);
    } else {
      _motion.changeNight(night, opening);
    }
    setState(() {});
  }

  void _changeNight(DateTime evening) {
    final night = SkyNight.of(_camp.spot, evening);
    setState(() => _live = false);
    _motion.changeNight(night, night.opening);
    _name();
  }

  Future<void> _changePlace(BuildContext context) async {
    final trek = await pickTrek(context, title: 'Look up from');
    if (trek == null || !mounted) return;
    _pick(null);
    setState(() => _camp = SkyCamp.on(trek));
    final (night, opening) = _present();
    _motion.changeNight(night, opening);
    _settle();
    _name();
  }

  // --------------------------------------------------------------- the names

  DateTime _namedAt = DateTime(0);

  void _renameLater() {
    if (_motion.clock.difference(_namedAt).inMinutes.abs() >= 6) _name();
  }

  /// The best few get their names written beside them, never a cloud of them.
  void _name() {
    _namedAt = _motion.clock;
    _motion.name({for (final seen in skyGuide.up(_motion.sky).take(7)) seen.sight.id});
  }

  void _pick(Sight? sight) {
    if (sight != null) Haptics.land();
    setState(() {
      _picked = sight;
      _card = GlobalKey();
    });
    _motion.pick(sight);
    if (sight == null) return _motion.makeRoom(null);
    // The card is as tall as its story. Once it lies there, what it is about
    // comes to the middle of the sky that is left above it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final room = _room.currentContext?.findRenderObject() as RenderBox?;
      final card = _card.currentContext?.findRenderObject() as RenderBox?;
      final page = _pageKey.currentContext?.size;
      if (room == null || card == null || page == null) return;
      final top = room.localToGlobal(Offset.zero).dy;
      _motion.makeRoom((top + (room.size.height - card.size.height) * .46) / page.height);
    });
  }

  final _taps = QuickTaps();

  void _tap(Offset spot, Size size) {
    if (!_taps.isFirst(spot)) return;
    final sight = sightAt(spot, _motion.view(size), _motion.sky, starMap);
    if (sight != _picked) _pick(sight);
  }

  Future<void> _whatsUp(BuildContext context) async {
    final choice = await showWhatsUp(
      context,
      sky: _motion.sky,
      night: _motion.night,
      nightOut: _onTripNight ? null : ref.read(nightOutProvider(_camp.trek.id)),
    );
    if (!mounted) return;
    switch (choice) {
      case LookAt(:final sight, :final at):
        if (at != null) {
          setState(() => _live = false);
          _motion.goTo(at);
        }
        _pick(sight);
      case ChangeNight(:final evening):
        _changeNight(evening);
      case null:
    }
  }

  bool get _onTripNight =>
      ref.read(nightOutProvider(_camp.trek.id))?.isSameDay(_motion.night.sunset) ?? false;

  // --------------------------------------------------------------- the phone

  void _follow(bool on) {
    setState(() {
      _following = on;
      _lost = false;
    });
    if (!on) _motion.follow(null);
    _sense();
  }

  void _sense() {
    final on =
        _following &&
        _inFront &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    on ? _phone.start() : _phone.stop();
  }

  void _aim(Turn? held, {required bool steady}) {
    if (held != null) _motion.follow(held);
    if (steady == _lost) setState(() => _lost = !steady);
  }

  void _noCompass() {
    if (!mounted) return;
    _follow(false);
    showToast(
      _pageKey.currentContext ?? context,
      'This phone cannot tell where it points. Drag the sky with a finger instead.',
      icon: Icons.explore_off_outlined,
    );
  }

  final _pageKey = GlobalKey();
  final _room = GlobalKey();

  /// A new one for every card: while one fades into the next there are two.
  var _card = GlobalKey();

  // ---------------------------------------------------------------- the page

  double _pinchedFrom = 1;

  @override
  Widget build(BuildContext context) => Theme(
    data: TrailTheme.dark,
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: TrailTheme.bars(Palette.dark),
      child: ScreenLight(
        enabled: _following,
        child: Scaffold(
          backgroundColor: const Color(0xFF050A14),
          // The keyboard belongs to the sheet with the names, not to the sky.
          resizeToAvoidBottomInset: false,
          body: LayoutBuilder(
            key: _pageKey,
            builder: (context, box) => Stack(
              fit: StackFit.expand,
              children: [_sky(context, box.biggest), _controls(context, box.biggest)],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _sky(BuildContext context, Size size) => Semantics(
    image: true,
    label: 'The night sky over ${_camp.name}. The button What is up lists it in words.',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: (d) => _tap(d.localPosition, size),
      onScaleStart: (_) {
        _pinchedFrom = _motion.zoom;
        _motion.hold();
      },
      onScaleUpdate: (d) {
        if (d.pointerCount > 1) _motion.pinch(_pinchedFrom * d.scale);
        _motion.drag(d.focalPointDelta, size);
      },
      onScaleEnd: (d) => _motion.fling(d.velocity.pixelsPerSecond, size),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: StarPainter(_motion))),
          TwinkleLayer(motion: _motion),
          _figures(context, names: false),
          RepaintBoundary(
            child: CustomPaint(
              painter: LandPainter(
                motion: _motion,
                skyline: _skyline,
                tentsAt: _camp.tents ? _tentsAt : null,
                scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
              ),
            ),
          ),
          _figures(context, names: true),
        ],
      ),
    ),
  );

  Widget _figures(BuildContext context, {required bool names}) {
    final large = MediaQuery.textScalerOf(context).scale(1);
    return RepaintBoundary(
      child: CustomPaint(
        painter: FigurePainter(
          motion: _motion,
          names: names,
          clear: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top + 16 + 46 * large,
            bottom: MediaQuery.paddingOf(context).bottom + 90 + large * (large > 1.3 ? 85 : 60),
          ),
          sun: context.palette.sun,
          scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, Size size) {
    final picked = _picked;
    final now = _now;
    final tonight = SkyNight.around(_camp.spot, now);
    _begun = tonight.holds(now);
    return SafeArea(
      minimum: const EdgeInsets.only(top: 8),
      bottom: false,
      child: Column(
        children: [
          SkyHeader(
            place: _camp.name,
            detail: '${_camp.trek.name}, ${ref.altitude(_camp.altitudeM)}',
            onPlace: () => _changePlace(context),
          ),
          Expanded(
            key: _room,
            child: CardStage(
              cardKey: _card,
              sight: picked,
              motion: _motion,
              onClose: () => _pick(null),
              hint: _following && _lost
                  ? 'Turn the phone slowly in a figure of eight. Its compass is still looking for north.'
                  : null,
            ),
          ),
          SkyDock(
            short: picked != null && size.height / MediaQuery.textScalerOf(context).scale(1) < 480,
            motion: _motion,
            live: _live,
            tonight: tonight.sunset,
            begun: _begun,
            following: _following,
            onScrub: () {
              if (_live) setState(() => _live = false);
            },
            onPresent: () {
              Haptics.tap();
              _toPresent();
            },
            onList: () => _whatsUp(context),
            onFollow: () => _follow(!_following),
          ),
        ],
      ),
    );
  }
}
