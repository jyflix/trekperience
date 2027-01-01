import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import 'balanced.dart';

/// The valley the road comes out of, with the title in its sky. It folds down
/// to its ridge when the page needs the room.
class SignInHeader extends StatelessWidget {
  const SignInHeader({
    required this.height,
    required this.open,
    required this.title,
    required this.lede,
    required this.onBack,
    super.key,
  });

  /// First light over low hills, so that the sky is wide and dark enough to
  /// read on.
  static const scene = SceneSpec(
    seed: 42,
    land: Landform.rolling,
    ground: Ground.snow,
    flora: Flora.conifer,
    hour: 5.3,
    relief: .3,
    snowline: .9,
  );

  final double height;
  final bool open;
  final String title;
  final String lede;

  /// Null where there is nothing to go back to.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final light = Light.at(scene.hour, scene.air);
    final ink = light.wantsWhiteText ? Colors.white : Palette.day.ink;
    final tall = height * 1.34;
    final folded = pad.top + 8 + 46 + 44;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 1 : 0),
      duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
      curve: Motion.ascend,
      // Only the far half of the scene shows: the near half is the page, where
      // the road comes down to us.
      child: TiltBuilder(
        builder: (_, tilt) => Diorama(scene: scene, shift: tilt),
      ),
      builder: (context, t, land) => Stack(
        children: [
          // Folding hides the top of the scene. Large text can need more sky
          // than that, and then the scene grows with it.
          Positioned.fill(
            bottom: height - tall,
            child: LayoutBuilder(
              builder: (_, box) => OverflowBox(
                alignment: Alignment.bottomCenter,
                minHeight: math.max(tall, box.maxHeight),
                maxHeight: math.max(tall, box.maxHeight),
                child: land,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            child: RidgeEdge(color: context.palette.ground, seed: 4),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: lerp(folded, height, t)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(Space.gutter, pad.top + 8, Space.gutter, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (onBack != null)
                        RoundAction(
                          icon: Icons.arrow_back_rounded,
                          label: 'Back',
                          onPressed: onBack,
                          onScene: true,
                        ),
                      const Spacer(),
                      const _Helplines(),
                    ],
                  ),
                  ClipRect(
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      heightFactor: t,
                      child: Opacity(
                        opacity: t,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 100),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: Ascend.all([
                              Semantics(
                                header: true,
                                child: Text(title, style: Type.display.copyWith(color: ink)),
                              ),
                              const SizedBox(height: 6),
                              Balanced(
                                child: Text(lede, style: Type.body.copyWith(color: ink)),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Help must not wait behind a sign-in.
class _Helplines extends StatelessWidget {
  const _Helplines();

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.push(Routes.helplines),
    label: 'Helplines',
    focusRadius: BorderRadius.circular(23),
    child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x66101B24),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.phone_in_talk_rounded, size: 19, color: Colors.white),
          const SizedBox(width: 8),
          Text('Helplines', style: Type.label.copyWith(color: Colors.white)),
        ],
      ),
    ),
  );
}
