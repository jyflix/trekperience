import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'light.dart';
import 'plates.dart';
import 'scene.dart';
import 'scene_spec.dart';

typedef _Place = (SceneSpec, int, int);

/// Recently built scenes, shared by every [Diorama] so a card and the page it
/// opens into do not both pay for the same mountains.
abstract final class SceneCache {
  // Map literals keep insertion order, which makes this a tiny LRU. It holds
  // every stone beside the road of Explore, so that the way back costs nothing.
  static final _scenes = <_Place, Scene>{};
  static const _limit = 40;

  static final _waiting = <_Place, Size>{};
  static bool _asked = false;

  static _Place _place(SceneSpec spec, Size size) =>
      (spec, size.width.round(), size.height.round());

  @visibleForTesting
  static bool has(SceneSpec spec, Size size) => _scenes.containsKey(_place(spec, size));

  static Scene get(SceneSpec spec, Size size) {
    final place = _place(spec, size);
    _waiting.remove(place);
    final scene = _scenes.remove(place) ?? Scene(spec, size);
    _scenes[place] = scene;
    while (_scenes.length > _limit) {
      _scenes.remove(_scenes.keys.first);
    }
    return scene;
  }

  /// Builds a scene after this frame or one of the next, one after each. A list
  /// knows the size of a row well before anybody sees it, and the frame that
  /// shows the row should not have to wait for its mountains.
  static void getReady(SceneSpec spec, Size size) {
    final place = _place(spec, size);
    if (size.isEmpty || _scenes.containsKey(place)) return;
    _waiting[place] = size;
    _ask();
  }

  static void _ask() {
    if (_asked) return;
    _asked = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      if (_waiting.entries.firstOrNull case final next?) get(next.key.$1, next.value);
      if (_waiting.isNotEmpty) _ask();
    });
  }
}

/// A living view of a place.
///
/// Set [alive] to false in long lists: the scene is then one picture that is
/// painted once. Animation also stops by itself when motion is reduced or the
/// route is hidden.
class Diorama extends StatefulWidget {
  const Diorama({
    required this.scene,
    this.hour,
    this.shift,
    this.alive = true,
    this.trekker,
    this.moonPhase = .62,
    super.key,
  });

  final SceneSpec scene;

  /// Overrides the scene's own hour. Changes are animated by the caller.
  final double? hour;

  /// Parallax from scroll, tilt or drag: -1 to 1 on each axis.
  final ValueListenable<Offset>? shift;

  final bool alive;

  /// Places walkers along the trail, 0-1. Null hides them.
  final double? trekker;
  final double moonPhase;

  @override
  State<Diorama> createState() => _DioramaState();
}

class _DioramaState extends State<Diorama> with SingleTickerProviderStateMixin {
  // Start each scene at its own moment so a row of them never moves in step.
  late final _time = ValueNotifier<double>((widget.scene.seed % 17) * .9 + 2);

  /// Where the time stood when it last began to run. It goes on from there, or
  /// the clouds would jump.
  late double _from = _time.value;
  late final Ticker _ticker;
  bool _runs = false;

  final _plates = Plates.onPhones();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = _from + d.inMicroseconds / 1e6);
  }

  void _sync() {
    _runs = widget.alive && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (_runs && !_ticker.isActive) {
      _from = _time.value;
      _ticker.start();
    } else if (!_runs && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Diorama old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _plates?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: _Canvas(
        isComplex: true,
        willChange: widget.alive,
        size: Size.infinite,
        painter: _DioramaPainter(
          spec: widget.scene,
          hour: widget.hour ?? widget.scene.hour,
          time: _time,
          shift: widget.shift,
          trekker: widget.trekker,
          moonPhase: widget.moonPhase,
          isStill: !_runs && widget.shift == null,
          plates: _plates,
          pixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
        ),
      ),
    ),
  );
}

/// Has the scene built as soon as its size is known.
class _Canvas extends CustomPaint {
  const _Canvas({
    required _DioramaPainter super.painter,
    super.size,
    super.isComplex,
    super.willChange,
  });

  @override
  RenderCustomPaint createRenderObject(BuildContext context) => _RenderCanvas(
    painter: painter,
    preferredSize: size,
    isComplex: isComplex,
    willChange: willChange,
  );
}

class _RenderCanvas extends RenderCustomPaint {
  _RenderCanvas({super.painter, super.preferredSize, super.isComplex, super.willChange});

  @override
  void performLayout() {
    super.performLayout();
    if (painter case final _DioramaPainter scenery) SceneCache.getReady(scenery.spec, size);
  }
}

class _DioramaPainter extends CustomPainter {
  _DioramaPainter({
    required this.spec,
    required this.hour,
    required this.time,
    required this.shift,
    required this.trekker,
    required this.moonPhase,
    required this.isStill,
    required this.plates,
    required this.pixelRatio,
  }) : super(repaint: Listenable.merge([time, shift, plates]));

  final SceneSpec spec;
  final double hour;
  final ValueNotifier<double> time;
  final ValueListenable<Offset>? shift;
  final double? trekker;
  final double moonPhase;

  /// Whether nothing in it moves, neither by itself nor with the phone.
  final bool isStill;
  final Plates? plates;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final now = SceneMoment(
      light: Light.at(hour, spec.air),
      time: time.value,
      shift: shift?.value ?? Offset.zero,
      trekker: trekker,
      moonPhase: moonPhase,
    );
    Plates? of(Object subject) => plates?.turnTo(subject, pixelRatio) ?? false ? plates : null;
    if (isStill) {
      of((spec, size, hour, now.time, trekker, moonPhase)).keep(
        canvas,
        'all',
        Offset.zero & size,
        (canvas) => SceneCache.get(spec, size).paint(canvas, now),
      );
    } else {
      // The plates go with this very scene, and the cache may have built another.
      final scene = SceneCache.get(spec, size);
      scene.paint(canvas, now, of((scene, hour)));
    }
  }

  @override
  bool shouldRepaint(_DioramaPainter old) =>
      old.spec != spec ||
      old.hour != hour ||
      old.trekker != trekker ||
      old.moonPhase != moonPhase ||
      old.shift != shift ||
      old.isStill != isStill ||
      old.pixelRatio != pixelRatio;
}
