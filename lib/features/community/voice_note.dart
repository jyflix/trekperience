import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/ui/layout.dart';
import 'voice.dart';

/// In place of something to write on, for whoever cannot write right now: why,
/// and what would change it.
class VoiceNote extends ConsumerWidget {
  const VoiceNote(this.voice, {super.key});

  final Voice voice;

  static const _embers = SceneSpec(
    seed: 11,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.conifer,
    landmarks: {Landmark.tents},
    hour: 22,
    relief: .6,
    snowline: .85,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (voice) {
    Voice.notReady => EmptyState(
      title: 'You can write once you are trail-ready',
      message:
          '${stepsLine(ref.watch(stepsDoneProvider))}. Until then you can read everything, and '
          'say shabash.',
      scene: _embers,
      action: 'Finish the steps',
      onAction: () => context.push(Routes.trailReady),
    ),
    Voice.paused => const EmptyState(
      title: 'Your account is paused',
      message: 'You can read everything at the campfire, but not write.',
      scene: _embers,
    ),
    Voice.closed || Voice.open => const EmptyState(
      title: 'The campfire is closed for now',
      message: 'Nobody can write at the moment. Everything that was said is still there to read.',
      scene: _embers,
    ),
  };
}
