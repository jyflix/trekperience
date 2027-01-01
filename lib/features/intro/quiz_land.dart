import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/scene_spec.dart';

/// A piece of country that turns into another one in front of you.
///
/// Every new [scene] dissolves over the last, which stays whole underneath.
/// Hour, distance and walkers move on by themselves and belong to all layers,
/// so a change of land and a change of light can overlap.
class QuizLand extends StatefulWidget {
  const QuizLand({
    required this.scene,
    required this.hour,
    required this.closeness,
    this.walked,
    super.key,
  });

  final SceneSpec scene;

  /// May run past 24. Going back to an earlier hour runs through the night
  /// into the next day.
  final double hour;

  /// 1 shows all of the land, more brings it nearer.
  final double closeness;

  /// How far along the trail the walkers are, 0 to 1. Null for none.
  final double? walked;

  @override
  State<QuizLand> createState() => _QuizLandState();
}

class _QuizLandState extends State<QuizLand> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: Motion.grand, value: 1);
  late final _now = ValueNotifier((
    hour: widget.hour,
    near: widget.closeness,
    walked: widget.walked ?? 0.0,
  ));
  late var _from = _now.value;

  @override
  void initState() {
    super.initState();
    _turn.addListener(_move);
  }

  @override
  void didUpdateWidget(QuizLand old) {
    super.didUpdateWidget(old);
    if (old.hour == widget.hour &&
        old.closeness == widget.closeness &&
        old.walked == widget.walked) {
      return;
    }
    _from = _now.value;
    // A night passes before an earlier hour comes round again.
    final hours = (widget.hour - _from.hour) % 24;
    _turn.duration = hours > 7 ? Motion.grand * 1.6 : Motion.grand;
    Motion.reduced(context) ? _turn.value = 1 : _turn.forward(from: 0);
  }

  void _move() {
    final t = Motion.cross.transform(_turn.value);
    final hours = (widget.hour - _from.hour) % 24;
    final to = widget.walked ?? _from.walked;
    _now.value = (
      hour: (_from.hour + hours * t) % 24,
      near: _from.near + (widget.closeness - _from.near) * t,
      walked: _from.walked + (to - _from.walked) * t,
    );
  }

  @override
  void dispose() {
    _turn.dispose();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: ValueListenableBuilder(
      valueListenable: _now,
      builder: (_, now, land) =>
          Transform.scale(scale: now.near, alignment: const Alignment(0, .62), child: land),
      // What the land keeps as a picture has to be sharp from this near.
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(devicePixelRatio: MediaQuery.devicePixelRatioOf(context) * widget.closeness),
        child: TiltBuilder(
          builder: (_, tilt) => AnimatedSwitcher(
            duration: Motion.grand * .8,
            reverseDuration: Motion.grand * .8,
            switchInCurve: Curves.easeInOut,
            // The old land stays whole until the new one covers it. Fading both
            // would let the page show through half way.
            switchOutCurve: const Threshold(0),
            transitionBuilder: plainFade,
            layoutBuilder: (now, before) =>
                Stack(fit: StackFit.expand, children: [...before, ?now]),
            child: _Layer(
              key: ValueKey(widget.scene),
              scene: widget.scene,
              now: _now,
              tilt: tilt,
              walkers: widget.walked != null,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Layer extends StatelessWidget {
  const _Layer({
    required this.scene,
    required this.now,
    required this.tilt,
    required this.walkers,
    super.key,
  });

  final SceneSpec scene;
  final ValueListenable<({double hour, double near, double walked})> now;
  final ValueListenable<Offset> tilt;
  final bool walkers;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: now,
    builder: (_, now, _) =>
        Diorama(scene: scene, hour: now.hour, shift: tilt, trekker: walkers ? now.walked : null),
  );
}
