import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/theme.dart';
import '../../core/ui/scene_header.dart';

/// The top of the settings. When the app turns dark the sun goes down here,
/// and when it turns light again a new day comes up: time only runs forward.
class SettingsSky extends StatefulWidget {
  const SettingsSky({required this.scene, required this.night, super.key});

  final SceneSpec scene;
  final bool night;

  @override
  State<SettingsSky> createState() => _SettingsSkyState();
}

class _SettingsSkyState extends State<SettingsSky> with SingleTickerProviderStateMixin {
  static const _day = 10.0, _night = 20.4;

  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
    value: 1,
  );
  late double _to = widget.night ? _night : _day;
  late double _from = _to;

  double get _hour => _from + (_to - _from) * Motion.cross.transform(_turn.value);

  @override
  void didUpdateWidget(SettingsSky old) {
    super.didUpdateWidget(old);
    if (old.night == widget.night) return;
    _from = _hour;
    final at = widget.night ? _night : _day;
    _to = at + (_from / 24).floor() * 24;
    // Somebody who changes their mind at dusk still sees the night through.
    if (_to < _from) _to += 24;
    Motion.reduced(context) ? _turn.value = 1 : _turn.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, _) {
      final hour = _hour % 24;
      final white = Light.at(hour, widget.scene.air).wantsWhiteText;
      return SceneHeader(
        title: 'Settings',
        scene: widget.scene,
        hour: hour,
        height: 250,
        wrapScene: (scene) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: white ? TrailTheme.overScene : TrailTheme.bars(Palette.day),
          child: scene,
        ),
      );
    },
  );
}
