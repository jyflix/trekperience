import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/fade.dart';
import '../motion/motion.dart';
import '../scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../scenery/plates.dart';
import '../theme/palette.dart';
import '../theme/space.dart';
import '../theme/type.dart';
import 'india_shapes.dart';

/// The map's geometry, parsed once and shared.
abstract final class IndiaGeometry {
  static final Map<String, Path> states = {for (final s in indiaStates) s.code: _path(s.rings)};

  static final Map<String, String> names = {for (final s in indiaStates) s.code: s.name};

  static final Path outline = _path(indiaOutline);

  static final List<PathMetric> strokes = outline.computeMetrics().toList();

  /// Where a state's name sits: the middle of its largest piece.
  static final Map<String, Rect> bounds = {
    for (final s in indiaStates)
      s.code: _path([s.rings.reduce((a, b) => a.length > b.length ? a : b)]).getBounds(),
  };

  static Path _path(List<String> rings) {
    final path = Path();
    for (final ring in rings) {
      final n = ring.split(' ');
      for (var i = 0; i + 1 < n.length; i += 2) {
        final x = int.parse(n[i]) / 10, y = int.parse(n[i + 1]) / 10;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      path.close();
    }
    return path;
  }

  /// Latitude and longitude to map units. Mercator, fitted to the artwork.
  static Offset project(double lat, double lng) {
    final merc = math.log(math.tan(math.pi / 4 + lat * math.pi / 360)) * 180 / math.pi;
    return Offset(20.93672129 * lng - 1427.70375262, -20.96084683 * merc + 837.56390245);
  }

  /// [project] the other way round.
  static ({double lat, double lng}) unproject(Offset at) {
    final merc = (837.56390245 - at.dy) / 20.96084683;
    return (
      lat: (math.atan(math.exp(merc * math.pi / 180)) - math.pi / 4) * 360 / math.pi,
      lng: (at.dx + 1427.70375262) / 20.93672129,
    );
  }

  /// The code of the state at a place, or null at sea and abroad.
  static String? stateAt(double lat, double lng) => _stateOn(project(lat, lng));

  static String? _stateOn(Offset at) {
    for (final MapEntry(key: code, value: shape) in states.entries) {
      if (shape.contains(at)) return code;
    }
    return null;
  }

  /// The map code for a state's name. Ladakh and Jammu & Kashmir share a shape
  /// in the source artwork.
  static String? codeOf(String state) {
    final s = state.toLowerCase();
    if (s.contains('ladakh') || s.contains('kashmir')) return 'jk';
    if (s.contains('andaman')) return 'an';
    for (final e in names.entries) {
      if (e.value.toLowerCase() == s) return e.key;
    }
    return null;
  }
}

/// Something marked on the map.
class MapPin {
  const MapPin({
    required this.id,
    required this.lat,
    required this.lng,
    required this.color,
    this.label,
    this.pulse = false,
    this.dim = false,
  });

  final String id;
  final double lat;
  final double lng;

  /// The cap of the little stone.
  final Color color;

  /// Shown beside the pin when it is selected, and read out.
  final String? label;

  /// Sends out rings. For something happening now.
  final bool pulse;

  /// Filtered out, but still worth seeing.
  final bool dim;

  Offset get _at => IndiaGeometry.project(lat, lng);
}

/// Where the map should look. Null zoom fits the whole country.
typedef MapFocus = ({double lat, double lng, double zoom});

/// India, drawn by hand-sized strokes, with places marked as milestones.
///
/// The outline is traced when the map first appears, the states fill in, and
/// then the stones drop. Pins that would overlap gather into a counted one;
/// tapping it goes closer.
class IndiaMap extends StatefulWidget {
  const IndiaMap({
    this.pins = const [],
    this.selected,
    this.onPin,
    this.lit = const {},
    this.heat = const {},
    this.onState,
    this.onPlace,
    this.focus,
    this.onLook,
    this.interactive = true,
    this.inPage = false,
    this.drawIn = true,
    this.padding = const EdgeInsets.all(14),
    this.semanticLabel,
    super.key,
  });

  final List<MapPin> pins;
  final String? selected;
  final ValueChanged<MapPin>? onPin;

  /// State codes painted in sunlight.
  final Set<String> lit;

  /// State codes shaded by amount, 0-1. One hue, light to strong.
  final Map<String, double> heat;
  final ValueChanged<String>? onState;

  /// Where on the land a finger came down. Without [onPin] the pins let it
  /// through, so that one can be moved by a little.
  final ValueChanged<({double lat, double lng})>? onPlace;
  final MapFocus? focus;

  /// Where fingers have left the map looking, null for the whole country. Give
  /// it back as [focus] to keep the two together.
  final ValueChanged<MapFocus?>? onLook;

  /// Whether fingers can pan and zoom. Taps work either way. In a page that
  /// scrolls, a map of the whole country leaves one finger to the page.
  final bool interactive;

  /// Leaves one finger to the page closer by as well, so that a map in the
  /// middle of a long page never holds up the scrolling. Two fingers move it,
  /// and so does a mouse, which scrolls with its wheel.
  final bool inPage;
  final bool drawIn;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  State<IndiaMap> createState() => _IndiaMapState();
}

class _IndiaMapState extends State<IndiaMap> with TickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 2300));
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  late final _pick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );

  /// Centre in map units and magnification over the fitted size.
  final _camera = ValueNotifier<(Offset, double)>((
    const Offset(indiaFrameWidth / 2, indiaFrameHeight / 2),
    1,
  ));
  (Offset, double) _from = (Offset.zero, 1), _to = (Offset.zero, 1);
  Size _size = Size.zero;
  Offset _grabbed = Offset.zero;
  double _grabbedZoom = 1;

  /// Runs after a tap on open country, while a second one would make it a
  /// double tap.
  Timer? _first;
  Offset _firstAt = Offset.zero;
  bool _firstHitStone = false;
  static const _maxZoom = 9.0;

  /// Keeps the land while nobody moves it.
  final _plates = Plates.onPhones();

  static const _whole = (Offset(indiaFrameWidth / 2, indiaFrameHeight / 2), 1.0);

  double get _fit {
    final w = _size.width - widget.padding.horizontal, h = _size.height - widget.padding.vertical;
    return math.max(.01, math.min(w / indiaFrameWidth, h / indiaFrameHeight));
  }

  Offset get _middle => Offset(
    widget.padding.left + (_size.width - widget.padding.horizontal) / 2,
    widget.padding.top + (_size.height - widget.padding.vertical) / 2,
  );

  Offset _toScreen(Offset map) => _middle + (map - _camera.value.$1) * (_fit * _camera.value.$2);
  Offset _toMap(Offset screen) => _camera.value.$1 + (screen - _middle) / (_fit * _camera.value.$2);

  @override
  void initState() {
    super.initState();
    _fly.addListener(() {
      final t = Motion.cross.transform(_fly.value);
      _camera.value = (
        Offset.lerp(_from.$1, _to.$1, t)!,
        // Zoom feels even when it moves by ratio, not by difference.
        math.exp(lerp(math.log(_from.$2), math.log(_to.$2), t)),
      );
    });
    if (widget.focus case final f?) _camera.value = (IndiaGeometry.project(f.lat, f.lng), f.zoom);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = Motion.reduced(context);
    if (!widget.drawIn || still) {
      _draw.value = 1;
    } else if (_draw.value == 0) {
      _draw.forward();
    }
    _syncPulse();
  }

  void _syncPulse() {
    final run = widget.pins.any((p) => p.pulse) && !Motion.reduced(context);
    if (run && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!run && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void didUpdateWidget(IndiaMap old) {
    super.didUpdateWidget(old);
    _syncPulse();
    if (old.selected != widget.selected) _pick.forward(from: 0);
    if (old.focus != widget.focus) {
      final f = widget.focus;
      _flyTo(f == null ? _whole : (IndiaGeometry.project(f.lat, f.lng), f.zoom));
    }
  }

  void _flyTo((Offset, double) to) {
    if (Motion.reduced(context)) {
      _camera.value = to;
      return;
    }
    _from = _camera.value;
    _to = to;
    _fly.forward(from: 0);
  }

  /// Keeps the country on screen however hard it is flung.
  (Offset, double) _bounded(Offset centre, double zoom) {
    final z = zoom.clamp(1.0, _maxZoom);
    final slackX = math.max(0.0, indiaFrameWidth / 2 - (_size.width / 2) / (_fit * z) + 40);
    final slackY = math.max(0.0, indiaFrameHeight / 2 - (_size.height / 2) / (_fit * z) + 40);
    return (
      Offset(
        centre.dx.clamp(indiaFrameWidth / 2 - slackX, indiaFrameWidth / 2 + slackX),
        centre.dy.clamp(indiaFrameHeight / 2 - slackY, indiaFrameHeight / 2 + slackY),
      ),
      z,
    );
  }

  /// Whether fingers on the map may move it.
  bool _isHeld = false;

  void _scaleStart(ScaleStartDetails d) {
    _isHeld = !widget.inPage || d.pointerCount > 1 || d.kind == PointerDeviceKind.mouse;
    if (!_isHeld) return;
    // The tap before this waits to see whether a second one follows. This did, and
    // the map must not fly off from under the hand.
    _first?.cancel();
    _fly.stop();
    _grabbed = _toMap(d.localFocalPoint);
    _grabbedZoom = _camera.value.$2;
  }

  void _scaleUpdate(ScaleUpdateDetails d) {
    if (!_isHeld) return;
    final z = (_grabbedZoom * d.scale).clamp(1.0, _maxZoom);
    _camera.value = _bounded(_grabbed - (d.localFocalPoint - _middle) / (_fit * z), z);
  }

  List<_Cluster> _clusters() {
    final groups = <_Cluster>[];
    // The selected pin never disappears into a group.
    final order = [
      ...widget.pins.where((p) => p.id == widget.selected),
      ...widget.pins.where((p) => p.id != widget.selected),
    ];
    for (final p in order) {
      final at = _toScreen(p._at);
      final near = groups.where(
        (g) => g.pins.first.id != widget.selected && g.dim == p.dim && (g.at - at).distance < 27,
      );
      if (near.isEmpty || p.id == widget.selected) {
        groups.add(_Cluster([p], at));
      } else {
        near.first.add(p, at);
      }
    }
    return groups..sort((a, b) => a.at.dy.compareTo(b.at.dy));
  }

  /// Flies somewhere a finger asked for.
  void _go((Offset, double) to) {
    _flyTo(to);
    _look(to);
  }

  void _look((Offset, double) camera) {
    final (centre, zoom) = camera;
    final at = IndiaGeometry.unproject(centre);
    widget.onLook?.call(zoom < 1.05 ? null : (lat: at.lat, lng: at.lng, zoom: zoom));
  }

  /// Stones and places answer at once. A state waits until it is sure that no
  /// second tap follows, because a page may step back when it is tapped, and two
  /// quick taps come closer.
  void _tap(Offset at) {
    final isSecond = (_first?.isActive ?? false) && (at - _firstAt).distance < kDoubleTapSlop * .6;
    _first?.cancel();
    // Whoever taps a stone twice means that stone, and by now the map has moved.
    if (isSecond && _firstHitStone) return;
    _Cluster? best;
    var reach = 30.0;
    for (final g in widget.onPin == null ? const <_Cluster>[] : _clusters()) {
      // Stones stand on their point, so aim for the middle of the stone.
      final d = (g.at - const Offset(0, 13) - at).distance;
      if (d < reach) {
        best = g;
        reach = d;
      }
    }
    _firstAt = at;
    _firstHitStone = best != null;
    if (best != null) {
      _first = Timer(kDoubleTapTimeout + kPressTimeout, () {});
      Haptics.tap();
      if (best.pins.length == 1) {
        widget.onPin?.call(best.pins.single);
      } else {
        _openCluster(best);
      }
      return;
    }
    if (isSecond) {
      final z = _camera.value.$2;
      return _go(z >= _maxZoom * .9 ? _whole : _bounded(_toMap(at), z * 2.2));
    }
    final on = _toMap(at), state = IndiaGeometry._stateOn(on);
    if (state != null && (widget.onState ?? widget.onPlace) != null) {
      Haptics.tick();
      widget.onPlace?.call(IndiaGeometry.unproject(on));
    }
    void tellState() {
      if (state != null) widget.onState?.call(state);
    }

    if (!widget.interactive) return tellState();
    _first = Timer(kDoubleTapTimeout + kPressTimeout, tellState);
  }

  void _openCluster(_Cluster g) {
    final pts = [for (final p in g.pins) p._at];
    var box = Rect.fromPoints(pts.first, pts.first);
    for (final p in pts) {
      box = box.expandToInclude(Rect.fromPoints(p, p));
    }
    final room = math.min(
      _size.width * .55 / math.max(.5, box.width * _fit),
      _size.height * .5 / math.max(.5, box.height * _fit),
    );
    final zoom = math.max(_camera.value.$2 * 1.9, room).clamp(1.0, _maxZoom);
    if (zoom <= _camera.value.$2 * 1.02) {
      // As close as the map goes: step through the pins instead.
      final i = g.pins.indexWhere((p) => p.id == widget.selected);
      widget.onPin?.call(g.pins[(i + 1) % g.pins.length]);
      return;
    }
    _go((box.center, zoom));
  }

  @override
  void dispose() {
    _first?.cancel();
    _draw.dispose();
    _fly.dispose();
    _pulse.dispose();
    _pick.dispose();
    _camera.dispose();
    _plates?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel ?? 'Map of India',
    container: true,
    child: LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest.isFinite
            ? box.biggest
            : Size(box.maxWidth, box.maxWidth * indiaFrameHeight / indiaFrameWidth);
        final paint = CustomPaint(
          size: _size,
          painter: _MapPainter(
            this,
            context.palette,
            MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
            MediaQuery.devicePixelRatioOf(context),
          ),
        );
        return RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          // A screen reader taps the middle, wherever that is. What the map shows
          // is always in a list as well.
          excludeFromSemantics: true,
          gestures: {
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (r) => r.onTapUp = (d) => _tap(d.localPosition),
            ),
            if (widget.interactive) ...{
              _Grip: GestureRecognizerFactoryWithHandlers<_Grip>(
                () => _Grip(
                  (kind) =>
                      (!widget.inPage || kind == PointerDeviceKind.mouse) &&
                      _camera.value.$2 > 1.05,
                ),
                (r) => r
                  ..onStart = _scaleStart
                  ..onUpdate = _scaleUpdate
                  ..onEnd = (_) => _isHeld ? _look(_camera.value) : null,
              ),
            },
          },
          child: ClipRect(child: RepaintBoundary(child: paint)),
        );
      },
    ),
  );
}

/// One finger or two on the map. Inside a page that scrolls, the page would
/// have every upward drag before the map had made up its mind, so the map speaks
/// up first when there is somewhere to go: with two fingers, or closer by.
class _Grip extends ScaleGestureRecognizer {
  _Grip(this.isClose);

  final bool Function(PointerDeviceKind kind) isClose;
  final _down = <int, Offset>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _down[event.pointer] = event.position;
  }

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is! PointerMoveEvent) return;
    final from = _down[event.pointer];
    final moved = from == null ? 0 : (event.position - from).distance;
    if (pointerCount > 1 || isClose(event.kind) && moved > kTouchSlop * .7) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _down.clear();
    super.didStopTrackingLastPointer(pointer);
  }
}

class _Cluster {
  _Cluster(this.pins, this.at);

  final List<MapPin> pins;
  Offset at;

  bool get dim => pins.first.dim;

  void add(MapPin p, Offset where) {
    at = (at * pins.length.toDouble() + where) / (pins.length + 1);
    pins.add(p);
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.s, this.c, this.scaler, this.pixelRatio)
    : super(repaint: Listenable.merge([s._draw, s._camera, s._pulse, s._pick, s._plates]));

  final _IndiaMapState s;
  final Palette c;
  final TextScaler scaler;
  final double pixelRatio;

  /// Ranges, as little hand-drawn peaks: lat, lng, size.
  static const _ranges = [
    (34.6, 75.4, 1.0),
    (34.9, 77.4, 1.1),
    (33.4, 76.6, 1.0),
    (33.6, 78.4, 1.0),
    (32.2, 77.5, 1.0), //
    (31.2, 78.9, 1.0),
    (30.5, 79.9, 1.0),
    (27.75, 88.4, .8),
    (28.0, 92.2, .8),
    (28.8, 94.6, .9),
    (28.0, 96.4, .8), //
    (19.4, 73.8, .6),
    (17.9, 73.8, .6),
    (16.2, 74.0, .6),
    (14.3, 74.8, .6),
    (12.7, 75.6, .6),
    (10.6, 76.9, .7),
    (9.3, 77.2, .6), //
    (24.7, 73.0, .55),
    (26.0, 74.0, .5),
    (22.5, 78.3, .55),
    (18.2, 82.7, .55),
    (25.5, 91.4, .55),
    (25.5, 94.1, .6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = s._draw.value;
    final small = size.shortestSide < 190;
    final colours = Object.hashAll([
      ...IndiaGeometry.states.keys.map(_tone),
      c.info,
      c.line,
      c.inkFaint,
      c.inkSoft,
      c.onSun,
      c.night,
    ]);
    final look = (size, s._fit, s._middle, s._camera.value, colours, scaler);
    final isAtRest = (s._plates?.turnTo(look, pixelRatio) ?? false) && t == 1;
    (isAtRest ? s._plates : null).keep(
      canvas,
      'land',
      Offset.zero & size,
      (canvas) => _land(canvas, size, t, small),
    );
    _pins(canvas, size, t, small);
  }

  void _land(Canvas canvas, Size size, double t, bool small) {
    final zoom = s._camera.value.$2;
    final k = s._fit * zoom;
    final origin = s._toScreen(Offset.zero);

    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(k);

    final fill = smoothstep(.38, .72, t);
    // Water lines, as on an engraved chart.
    if (!small && fill > 0) {
      for (final (w, a) in [(26.0, .05), (16.0, .07), (7.0, .10)]) {
        canvas.drawPath(
          IndiaGeometry.outline,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = w / k
            ..color = c.info.withValues(alpha: a * fill),
        );
      }
    }
    if (fill > 0) {
      for (final e in IndiaGeometry.states.entries) {
        canvas.drawPath(e.value, Paint()..color = _tone(e.key).withValues(alpha: fill));
      }
      final border = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (small ? .5 : .9) / k
        ..strokeJoin = StrokeJoin.round
        ..color = c.line.withValues(alpha: fill * (small ? .7 : 1));
      for (final p in IndiaGeometry.states.values) {
        canvas.drawPath(p, border);
      }
    }
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (small ? 1.0 : 1.6) / k
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = c.night ? const Color(0xFF5E7888) : const Color(0xFF41576A);
    final traced = Motion.cross.transform(clamp01(t / .58));
    Offset? pen;
    if (traced >= 1) {
      canvas.drawPath(IndiaGeometry.outline, ink);
    } else {
      for (final m in IndiaGeometry.strokes) {
        canvas.drawPath(m.extractPath(0, m.length * traced), ink);
      }
      final m = IndiaGeometry.strokes.first;
      pen = m.getTangentForOffset(m.length * traced)?.position;
    }
    canvas.restore();

    if (pen != null && traced > 0) {
      canvas.drawCircle(s._toScreen(pen), 4.5, Paint()..color = c.sun);
    }
    if (!small) {
      _hills(canvas, smoothstep(.6, .9, t), k);
      if (zoom > 1.7) _names(canvas, size, smoothstep(1.7, 2.3, zoom) * fill, k);
    }
  }

  Color _tone(String state) => switch (s.widget.heat[state]) {
    final heat? => Color.lerp(c.sunWash, c.sun, clamp01(heat))!,
    _ when s.widget.lit.contains(state) => c.sun,
    _ => c.night ? const Color(0xFF1B2C38) : const Color(0xFFFDFEFE),
  };

  void _hills(Canvas canvas, double t, double k) {
    if (t <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c.inkFaint.withValues(alpha: .75 * t);
    final grow = math.pow(k, .55).toDouble();
    for (final (lat, lng, size) in _ranges) {
      final p = s._toScreen(IndiaGeometry.project(lat, lng));
      final h = 13.0 * size * grow;
      canvas.drawPath(
        Path()
          ..moveTo(p.dx - h * 1.1, p.dy)
          ..lineTo(p.dx - h * .25, p.dy - h * t)
          ..lineTo(p.dx + h * .35, p.dy - h * .28)
          ..moveTo(p.dx - h * .25, p.dy - h * t)
          ..lineTo(p.dx - h * .12, p.dy - h * .4)
          ..moveTo(p.dx + h * .1, p.dy - h * .45)
          ..lineTo(p.dx + h * .55, p.dy - h * .8 * t)
          ..lineTo(p.dx + h * 1.2, p.dy),
        paint,
      );
    }
  }

  void _names(Canvas canvas, Size size, double alpha, double k) {
    for (final e in IndiaGeometry.bounds.entries) {
      final at = s._toScreen(e.value.center);
      if (!(Offset.zero & size).inflate(20).contains(at)) continue;
      // At night the land is dark, all but what the sun is on.
      final tone = _tone(e.key), bright = c.night && tone.computeLuminance() > .3;
      final text = TextPainter(
        text: TextSpan(
          text: IndiaGeometry.names[e.key],
          style: Type.caption
              .vary(width: 88, weight: 520)
              .copyWith(
                color: (bright ? c.onSun : c.inkSoft).withValues(alpha: alpha * .9),
                // A long name runs out over its neighbours, which are dark.
                shadows: [
                  if (bright)
                    for (final blur in const [1.0, 2.0, 4.0])
                      Shadow(
                        color: tone.withValues(alpha: alpha),
                        blurRadius: blur,
                      ),
                ],
              ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 2,
      )..layout(maxWidth: 110);
      if (text.width < e.value.width * k * 1.05) {
        text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
      }
      text.dispose();
    }
  }

  void _pins(Canvas canvas, Size size, double t, bool small) {
    final groups = s._clusters();
    _Cluster? chosen;
    for (final (i, g) in groups.indexed) {
      if (g.pins.first.id == s.widget.selected) {
        chosen = g;
        continue;
      }
      _pin(canvas, g, _drop(t, i, groups.length), small, 0);
    }
    if (chosen != null) {
      final p = Curves.easeOutBack.transform(s._pick.value);
      _pin(canvas, chosen, _drop(t, 0, 1), small, p);
      if (chosen.pins.first.label case final label?) {
        _label(canvas, size, chosen.at, label, s._pick.value);
      }
    }
  }

  static double _drop(double t, int i, int n) => clamp01((t - .66 - .14 * i / math.max(1, n)) / .2);

  void _pin(Canvas canvas, _Cluster g, double t, bool small, double picked) {
    if (t <= 0) return;
    final fall = Curves.easeOutBack.transform(t);
    final many = g.pins.length > 1;
    final w = (small ? 9.0 : (many ? 21.0 : 16.0)) * (1 + .5 * picked);
    final h = w * 1.34;
    final at = g.at + Offset(0, -34 * (1 - fall));
    final alpha = (g.dim ? .32 : 1.0) * clamp01(t * 2.5);

    if (g.pins.any((p) => p.pulse) && t >= 1) {
      for (final phase in [0.0, .5]) {
        final u = (s._pulse.value + phase) % 1;
        canvas.drawCircle(
          g.at,
          6 + 26 * u,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = g.pins.first.color.withValues(alpha: .7 * (1 - u)),
        );
      }
    }
    canvas.drawOval(
      Rect.fromCenter(center: g.at, width: w * (.7 + .4 * fall), height: w * .3),
      Paint()..color = const Color(0xFF071219).withValues(alpha: .22 * alpha),
    );
    final box = Rect.fromLTWH(at.dx - w / 2, at.dy - h, w, h);
    final stone = StoneBorder(foot: w * .12).getOuterPath(box);
    canvas.faded(alpha, box.inflate(3), () {
      canvas
        ..drawPath(
          stone,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = small ? 1.2 : 2.4
            ..color = c.night ? const Color(0xFF0B141B) : const Color(0xFF1B2B36),
        )
        ..drawPath(stone, Paint()..color = const Color(0xFFFDFCF7));
      // A group wears every cap in it, side by side.
      final caps = {for (final p in g.pins) p.color}.take(4).toList();
      canvas
        ..save()
        ..clipPath(stone);
      for (final (i, color) in caps.indexed) {
        canvas.drawRect(
          Rect.fromLTWH(
            box.left + w * i / caps.length,
            box.top,
            w / caps.length + .5,
            many ? h * .34 : h * .46,
          ),
          Paint()..color = color,
        );
      }
      canvas.restore();
      if (many && !small) {
        final n = TextPainter(
          text: TextSpan(
            text: '${g.pins.length}',
            style: Type.figure(13, weight: 760).copyWith(color: const Color(0xFF14202A)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        n
          ..paint(canvas, Offset(box.center.dx - n.width / 2, box.top + h * .37))
          ..dispose();
      }
    });
  }

  void _label(Canvas canvas, Size size, Offset at, String label, double t) {
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: Type.smallStrong.copyWith(color: c.night ? const Color(0xFF0E1D26) : Colors.white),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 190);
    final w = text.width + 20, h = text.height + 10;
    final left = (at.dx - w / 2).clamp(6.0, math.max<double>(6, size.width - w - 6));
    final below = at.dy - 52 < h;
    final box = Rect.fromLTWH(left, below ? at.dy + 9 : at.dy - 42 - h, w, h);
    final a = clamp01(t * 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(9)),
      Paint()
        ..color = (c.night ? const Color(0xFFE9EFF2) : const Color(0xFF15252F)).withValues(
          alpha: a,
        ),
    );
    if (a > .5) text.paint(canvas, box.topLeft + const Offset(10, 5));
    text.dispose();
  }

  @override
  bool shouldRepaint(_MapPainter old) => true;
}
