import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/quick_taps.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/word_cache.dart';
import '../../data/store/treks.dart';
import '../../domain/models/trek.dart';
import 'route_bar.dart';
import 'route_camera.dart';
import 'route_land.dart';
import 'route_marks.dart';
import 'route_painter.dart';
import 'route_profile.dart';
import 'route_sheet.dart';
import 'route_sketch.dart';
import 'route_stretch.dart';
import 'trek_detail_screen.dart' show NoSuchTrek;
import 'walk_plan.dart';

/// The route as a hand-drawn map that can be walked along with a finger.
class RouteMapScreen extends ConsumerWidget {
  const RouteMapScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    if (trek == null) return const NoSuchTrek();
    final plan = WalkPlan.of(trek);
    return plan.isDrawable
        ? _RoutePage(key: ValueKey(trekId), trek: trek, plan: plan)
        : NoRoute(trek: trek);
  }
}

class _RoutePage extends ConsumerStatefulWidget {
  const _RoutePage({required this.trek, required this.plan, super.key});

  final Trek trek;
  final WalkPlan plan;

  @override
  ConsumerState<_RoutePage> createState() => _RoutePageState();
}

class _RoutePageState extends ConsumerState<_RoutePage> with TickerProviderStateMixin {
  late final RouteSketch _sketch = RouteSketch(widget.plan, seed: widget.trek.scene.seed);
  late final TrailInk _ink = TrailInk(_sketch, markEvery: TrailInk.stepFor(widget.plan.km));
  late final RouteCamera _camera = RouteCamera(this);
  late final _drawn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late final _step = AnimationController(vsync: this)..addListener(_onStep);
  late final _layers = {
    for (final layer in RouteLayer.values)
      layer: AnimationController(vsync: this, duration: Motion.base, value: 1),
  };
  final _km = ValueNotifier<double>(0);
  final _words = WordCache();

  /// Whether the whole sheet is in view rather than the walker.
  bool _whole = true;
  bool _opened = false;

  /// Whether the land is there. To paint it takes longer than a frame lasts, so
  /// the page comes in with bare paper first.
  bool _hasLand = false;
  double _from = 0, _to = 0;
  Size _view = Size.zero;

  RouteSheet? _sheet;
  (bool, bool)? _look;
  RouteLand? _land;
  List<MapStone> _stones = const [];
  bool? _inFeet;

  WalkPlan get _plan => widget.plan;

  /// Across the round button over the map.
  static const _button = 46.0;

  /// How close the camera stands to the walker.
  static const _near = 1.12;

  @override
  void initState() {
    super.initState();
    _km.addListener(_follow);
    _drawn.addStatusListener((status) {
      if (status == AnimationStatus.completed && _whole && mounted) _toWalker(pull: 2.6);
    });
  }

  @override
  void dispose() {
    _drawn.dispose();
    _step.dispose();
    for (final layer in _layers.values) {
      layer.dispose();
    }
    _camera.dispose();
    _km.dispose();
    _words.dispose();
    _sheet?.dispose();
    super.dispose();
  }

  /// The pictures follow the theme and the unit of height.
  RouteSheet? _sheetFor({required bool night, required bool feet}) {
    if (_inFeet != feet) _stones = stonesOf(_sketch, widget.trek, feet: _inFeet = feet);
    // How much land is needed is known once the map has been laid out.
    if (_camera.land == null || !_hasLand && !Motion.reduced(context)) return null;
    final sheet = _sheet;
    if (sheet != null && _look == (night, feet)) return sheet;
    _look = (night, feet);
    final painted = RouteSheet.paint(
      _land ??= RouteLand(_sketch, widget.trek, bounds: _camera.land),
      night: night,
      feet: feet,
    );
    if (sheet != null) WidgetsBinding.instance.addPostFrameCallback((_) => sheet.dispose());
    return _sheet = painted;
  }

  Rect get _trail => _sketch.bounds.deflate(150);

  /// The zoom at which all of the trail can be seen, and land all round it.
  double get _wide {
    final fits = math.min(1.0, math.min(_view.width / _trail.width, _free / _trail.height));
    final land = _camera.land;
    if (land == null) return fits;
    return [fits, _view.width / land.width, _view.height / land.height].reduce(math.max);
  }

  /// The height between what lies over the map at its head and at its foot.
  double get _free => math.max(
    120,
    _view.height - RoutePainter.coveredAbove - RoutePainter.coveredBelow(_view.height) - 26,
  );

  /// Where to look to have all of it in that space.
  Offset get _wholeView => _trail.center.translate(
    0,
    (RoutePainter.coveredBelow(_view.height) - RoutePainter.coveredAbove - 26) / 2 / _wide,
  );

  /// As much land as the window shows of the whole route, and some to spare,
  /// because it grows and shrinks a little with the words below it.
  void _measureLand() {
    _camera.land = null;
    _camera.land = Rect.fromCenter(
      center: _wholeView,
      width: _view.width / _wide * 1.1,
      height: _view.height / _wide * 1.1,
    ).expandToInclude(_sketch.bounds);
  }

  void _onView(Size view) {
    if (view == _view || view.isEmpty) return;
    final isTurned = _opened && view.width != _view.width;
    _view = _camera.view = view;
    final still = Motion.reduced(context);
    _camera.still = still;
    if (isTurned) WidgetsBinding.instance.addPostFrameCallback((_) => _onTurned());
    if (_opened) return;
    _opened = true;
    _measureLand();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (still) {
        _drawn.value = 1;
        setState(() {
          _whole = false;
          _hasLand = true;
        });
        _camera.jump(_walkerView(), _near);
      } else {
        _camera.jump(_wholeView, _wide);
        // After the page has come in, so that nobody misses it.
        Future<void>.delayed(Motion.settle, () {
          if (!mounted) return;
          setState(() => _hasLand = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _drawn.value < 1) _drawn.forward();
          });
        });
      }
    });
  }

  /// A tablet that is laid on its side needs land of another shape.
  void _onTurned() {
    if (!mounted) return;
    setState(() {
      _measureLand();
      _land = null;
      _look = null;
    });
    _whole ? _camera.jump(_wholeView, _wide) : _camera.jump(_walkerView(), _near);
  }

  /// A little ahead of the walker, and low enough for the hill at the foot.
  Offset _walkerView() {
    final km = _km.value;
    final ahead = _sketch.at(math.min(_plan.km, km + _plan.km * .03));
    final middle = Offset.lerp(_sketch.at(km), ahead, .5)!;
    return middle.translate(0, _view.height * .1 / _near);
  }

  void _toWalker({double pull = 5}) {
    setState(() => _whole = false);
    _camera.lookAt(_walkerView(), zoom: _near, pull: pull);
  }

  void _toWhole() {
    setState(() => _whole = true);
    _camera.lookAt(_wholeView, zoom: _wide, pull: 5);
  }

  void _follow() {
    if (!_whole) _camera.lookAt(_walkerView(), pull: 9);
  }

  /// The finger on the hill.
  void _put(double km) {
    _step.stop();
    _finishInk();
    _km.value = km;
    if (_whole) _toWalker();
  }

  void _finishInk() {
    if (_drawn.value < 1) _drawn.value = 1;
  }

  /// Walks to the next stop, or the one before.
  void _walk(int by) {
    final at = _step.isAnimating ? _to : _km.value;
    final stops = _plan.stops;
    final next = by > 0
        ? stops.where((stop) => stop.km > at + .01).firstOrNull
        : stops.where((stop) => stop.km < at - .01).lastOrNull;
    if (next != null) _walkTo(next.km);
  }

  void _walkTo(double km) {
    _finishInk();
    if (_whole) _toWalker();
    if (Motion.reduced(context)) {
      _km.value = km;
      return;
    }
    _from = _km.value;
    _to = km;
    final share = (_to - _from).abs() / _plan.km;
    _step
      ..duration = Duration(milliseconds: (1000 + 2600 * share).round().clamp(1000, 2600))
      ..forward(from: 0).whenComplete(Haptics.land);
  }

  void _onStep() => _km.value = _from + (_to - _from) * Motion.cross.transform(_step.value);

  final _taps = QuickTaps();

  void _tap(Offset at) {
    if (!_taps.isFirst(at)) return;
    MapStone? nearest;
    var best = 34.0;
    for (final stone in _stones) {
      final foot = _camera.toScreen(stone.place.at, _view) + stone.aside + const Offset(0, -13);
      final away = (foot - at).distance;
      if (away < best) (nearest, best) = (stone, away);
    }
    if (nearest == null) return;
    Haptics.tap();
    final kms = nearest.place.kms;
    _walkTo(kms.reduce((a, b) => (b - _km.value).abs() < (a - _km.value).abs() ? b : a));
  }

  double _scaled = 1;

  void _drag(ScaleUpdateDetails d) {
    _finishInk();
    _step.stop();
    if (!_whole) setState(() => _whole = true);
    _camera.drag(
      by: d.focalPointDelta,
      scale: d.scale / _scaled,
      focal: d.localFocalPoint - _view.center(Offset.zero),
      furthest: _wide,
    );
    _scaled = d.scale;
  }

  void _toggle(RouteLayer layer) {
    final c = _layers[layer]!;
    final on = !_isOn(layer);
    setState(() => on ? _shown.add(layer) : _shown.remove(layer));
    Motion.reduced(context) ? c.value = on ? 1 : 0 : c.animateTo(on ? 1 : 0);
  }

  final _shown = {...RouteLayer.values};

  /// A walk of one day has no camps to take away.
  List<RouteLayer> get _useful => [
    for (final layer in RouteLayer.values)
      if (switch (layer) {
        RouteLayer.camps => _stones.any((stone) => stone.layer == layer),
        RouteLayer.water => _sketch.places.any(RouteLand.isWet),
        RouteLayer.heights => true,
      })
        layer,
  ];

  bool _isOn(RouteLayer layer) => _shown.contains(layer);

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final sheet = _sheetFor(night: c.night, feet: ref.feet);
    return Scaffold(
      backgroundColor: c.surface,
      body: LayoutBuilder(
        builder: (context, page) => Column(
          children: [
            RouteHeader(trek: widget.trek),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  _onView(box.biggest);
                  final hill = (box.maxHeight * .42).clamp(84.0, 124.0);
                  final isLow = box.maxHeight < 300;
                  final overview = Edged(
                    child: RoundAction(
                      icon: _whole ? Icons.hiking_rounded : Icons.zoom_out_map_rounded,
                      label: _whole ? 'Back to the walker' : 'See the whole route',
                      size: _button,
                      onPressed: () {
                        _finishInk();
                        _whole ? _toWalker() : _toWhole();
                      },
                    ),
                  );
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    fit: StackFit.expand,
                    children: [
                      Semantics(
                        container: true,
                        label:
                            'Sketch of the route, ${_sketch.places.length} places. '
                            'Use the slider below to walk along it.',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true,
                          onTapUp: (d) => _tap(d.localPosition),
                          onScaleStart: (_) => _scaled = 1,
                          onScaleUpdate: _drag,
                          child: RepaintBoundary(
                            child: ClipRect(
                              child: CustomPaint(
                                painter: RoutePainter(
                                  sketch: _sketch,
                                  name: widget.trek.devanagari,
                                  sheet: sheet,
                                  ink: _ink,
                                  stones: _stones,
                                  camera: _camera,
                                  km: _km,
                                  drawn: _drawn,
                                  layers: _layers,
                                  night: c.night,
                                  sun: c.sun,
                                  scaler: MediaQuery.textScalerOf(context)
                                      .clamp(maxScaleFactor: 1.3),
                                  words: _words,
                                  keepFree: isLow
                                      ? null
                                      : Rect.fromLTWH(
                                          box.maxWidth - Space.gutter - _button,
                                          box.maxHeight - hill - 6 - _button,
                                          _button,
                                          _button,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Row(
                          children: [
                            Expanded(
                              child: LayerChips(layers: _useful, isOn: _isOn, onTap: _toggle),
                            ),
                            // Where there is no room above the hill.
                            if (isLow)
                              Padding(
                                padding: const EdgeInsets.only(left: 6, right: Space.gutter),
                                child: overview,
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        child: RouteProfile(
                          plan: _plan,
                          km: _km,
                          onKm: _put,
                          onStep: _walk,
                          seed: widget.trek.scene.seed,
                          height: hill,
                        ),
                      ),
                      if (!isLow)
                        Positioned(right: Space.gutter, bottom: hill + 6, child: overview),
                    ],
                  );
                },
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: page.maxHeight * .36),
              child: SingleChildScrollView(
                padding: Space.pageOf(context)
                    .copyWith(top: 6, bottom: 14 + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RouteStretch(plan: _plan, km: _km, onStep: _walk),
                    RouteNote(trek: widget.trek),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
