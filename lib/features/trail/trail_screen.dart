import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/ui/layout.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'before_walk.dart';
import 'finish_sheet.dart';
import 'flag_planting.dart';
import 'trail_scene.dart';
import 'walking_view.dart';

/// The trail tab: what could be walked, the walk itself, and its end. The walk
/// belongs to the phone, so leaving this tab does not stop it.
class TrailScreen extends ConsumerStatefulWidget {
  const TrailScreen({super.key});

  @override
  ConsumerState<TrailScreen> createState() => _TrailScreenState();
}

class _TrailScreenState extends ConsumerState<TrailScreen> {
  /// A walk that has just been written down, held while its flag goes up.
  ({Trek trek, LiveTrek walk, TrekLog log})? _ended;

  Future<void> _finish(Trek trek) async {
    final walk = ref.read(myLiveTrekProvider);
    final ending = walk.phase == LivePhase.arrived
        ? Ending.done
        : await askEnding(overTabs(context), trek: trek, walk: walk);
    if (ending == null || !mounted) return;
    final live = ref.read(liveTrekProvider.notifier);
    if (ending == Ending.discarded) {
      live.discard();
      return;
    }
    // Read again: a simulated walk may have gone on behind the sheet.
    final last = ref.read(myLiveTrekProvider);
    final log = attempt(context, () => live.finish(complete: ending == Ending.done));
    if (log != null) setState(() => _ended = (trek: trek, walk: last, log: log));
  }

  Future<void> _tellStory(String logId) async {
    await context.push(Routes.recap(logId));
    if (mounted) setState(() => _ended = null);
  }

  @override
  Widget build(BuildContext context) {
    final trekId = ref.watch(myLiveTrekProvider.select((live) => live.isOn ? live.trekId : null));
    final trek = trekId == null ? null : ref.watch(trekByIdProvider(trekId));
    final ended = _ended;
    return AnimatedSwitcher(
      duration: Motion.settle,
      switchInCurve: Motion.ascend,
      switchOutCurve: const Interval(.5, 1),
      transitionBuilder: plainFade,
      layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
      child: switch ((ended, trek)) {
        (final ended?, _) => FlagPlanting(
          key: ValueKey(ended.log.id),
          trek: ended.trek,
          walk: ended.walk,
          log: ended.log,
          onDone: () => _tellStory(ended.log.id),
        ),
        (_, final trek?) => WalkingView(
          key: ValueKey(trek.id),
          trek: trek,
          onFinish: () => _finish(trek),
        ),
        _ when trekId != null => const _LostTrek(),
        _ => const BeforeWalk(),
      },
    );
  }
}

/// The trek of this walk has been taken off the app, so there is nothing to
/// show it on and nothing to log it under.
class _LostTrek extends ConsumerWidget {
  const _LostTrek();

  @override
  Widget build(BuildContext context, WidgetRef ref) => TabPage(
    title: 'Trail',
    children: [
      EmptyState(
        title: 'This trek is gone',
        message: 'It was taken out of the app while you were walking it.',
        action: 'Close the walk',
        onAction: () => ref.read(liveTrekProvider.notifier).discard(),
      ),
    ],
  );
}
