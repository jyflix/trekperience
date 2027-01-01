import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'light.dart';
import 'scene.dart';
import 'scene_spec.dart';

/// Recently built scenes, shared by every [Diorama] so a card and the page it
/// opens into do not both pay for the same mountains.
abstract final class SceneCache {
  // Map literals keep insertion order, which makes this a tiny LRU.
  static final _scenes = <(SceneSpec, int, int), Scene>{};
  static const _limit = 18;

  static Scene get(SceneSpec spec, Size size) {
    final key = (spec, size.width.round(), size.height.round());
    final hit = _scenes.remove(key);
    final scene = hit ?? Scene(spec, size);
    _scenes[key] = scene;
    while (_scenes.length > _limit) {
      _scenes.remove(_scenes.keys.first);
    }
    return scene;
  }
}

/// A living view of a place.
///
/// Set [alive] to false in long lists: the scene is then painted once and held.
/// Animation also stops by itself when motion is reduced or the route is hidden.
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

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = _from + d.inMicroseconds / 1e6);
  }

  void _sync() {
    final run = widget.alive && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (run && !_ticker.isActive) {
      _from = _time.value;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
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
        ),
      ),
    ),
  );
}

class _DioramaPainter extends CustomPainter {
  _DioramaPainter({
    required this.spec,
    required this.hour,
    required this.time,
    required this.shift,
    required this.trekker,
    required this.moonPhase,
  }) : super(repaint: Listenable.merge([time, shift]));

  final SceneSpec spec;
  final double hour;
  final ValueNotifier<double> time;
  final ValueListenable<Offset>? shift;
  final double? trekker;
  final double moonPhase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    SceneCache.get(spec, size).paint(
      canvas,
      SceneMoment(
        light: Light.at(hour, spec.air),
        time: time.value,
        shift: shift?.value ?? Offset.zero,
        trekker: trekker,
        moonPhase: moonPhase,
      ),
    );
  }

  @override
  bool shouldRepaint(_DioramaPainter old) =>
      old.spec != spec ||
      old.hour != hour ||
      old.trekker != trekker ||
      old.moonPhase != moonPhase ||
      old.shift != shift;
}
