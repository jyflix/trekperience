import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'check_post.dart';
import 'flag_words.dart';

/// Flips [flag]. Away from the ordinary asks first, back to it does not.
Future<void> flipFlag(BuildContext context, WidgetRef ref, PlatformFlag flag) async {
  final usual = flag.isUsual(ref.read(flagsProvider));
  void flip() {
    final flags = ref.read(flagsProvider);
    // Another admin may have been faster. Flipping it once more would undo what
    // both of them want.
    if (flag.isUsual(flags) == usual) ref.read(flagsProvider.notifier).set(flag.flip(flags));
  }

  if (usual) {
    final sure = await showTrailSheet<bool>(
      context,
      title: flag == PlatformFlag.drill ? 'Start an SOS drill?' : 'Close ${flag.noun}?',
      builder: (_) => _AreYouSure(flag),
    );
    if (sure != true || !context.mounted) return;
    if (attemptDo(context, flip)) Haptics.land();
  } else if (attemptDo(context, flip)) {
    Haptics.land();
    showToast(context, switch (flag) {
      PlatformFlag.drill => 'The drill is over. Every SOS is real again.',
      PlatformFlag.booking => 'Booking is open again.',
      PlatformFlag.campfire => 'The campfire is open again.',
      PlatformFlag.signUps => 'New accounts are open again.',
    });
  }
}

/// The parts of the app that can be closed, as check posts along one road.
class AppSwitches extends ConsumerWidget {
  const AppSwitches({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(flagsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final flag in PlatformFlag.values)
          CheckPost(
            usual: flag.isUsual(flags),
            mast: flag == PlatformFlag.drill,
            first: flag == PlatformFlag.values.first,
            last: flag == PlatformFlag.values.last,
            child: _Words(
              flag,
              usual: flag.isUsual(flags),
              onFlip: () => flipFlag(context, ref, flag),
            ),
          ),
      ],
    );
  }
}

class _Words extends ConsumerWidget {
  const _Words(this.flag, {required this.usual, required this.onFlip});

  final PlatformFlag flag;
  final bool usual;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final isDrill = flag == PlatformFlag.drill;
    final state = switch ((isDrill, usual)) {
      (true, true) => 'None running',
      (true, false) => 'Running',
      (false, true) => 'Open',
      (false, false) => 'Closed',
    };
    final flip = usual ? null : ref.watch(flagsProvider).flips[flag.flag];
    final by = flip == null ? null : ref.watch(userByIdProvider(flip.byId))?.name;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 148),
      child: Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MergeSemantics(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SnugText(flag.name, lines: 2, style: Type.title.ink(context)),
                        const SizedBox(height: 3),
                        Text(
                          state,
                          style: Type.smallStrong.copyWith(
                            color: usual
                                ? (isDrill ? c.inkSoft : c.good)
                                : (isDrill ? c.info : c.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(value: isDrill ? !usual : usual, onChanged: (_) => onFlip()),
                ],
              ),
            ),
            const SizedBox(height: 7),
            AnimatedSwitcher(
              duration: Motion.base,
              transitionBuilder: plainFade,
              layoutBuilder: (now, before) => Stack(children: [...before, ?now]),
              child: Column(
                key: ValueKey(usual),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(usual ? flag.does : flag.effect, style: Type.body.ink(context)),
                  if (flip != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      [?by, Format.ago(flip.at, ref.watch(clockProvider)())].join(', '),
                      style: Type.small.soft(context),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What is about to happen to whom, and the slide that does it.
class _AreYouSure extends ConsumerWidget {
  const _AreYouSure(this.flag);

  final PlatformFlag flag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final ahead = [
      for (final batch in ref.watch(batchesProvider))
        if (batch.status == BatchStatus.open &&
            today.daysUntil(batch.start) > 0 &&
            ref.watch(isLookedAfterProvider(batch.id)))
          batch,
    ];
    final booked = ahead.fold(0, (sum, batch) => sum + ref.watch(headsProvider(batch.id)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(flag.effect, style: Type.body.ink(context)),
        if (flag == PlatformFlag.booking) ...[
          const SizedBox(height: 10),
          Text(
            '${Format.plural(ahead.length, 'batch', 'batches')} on sale, with '
            '${Format.plural(booked, 'person', 'people')} booked.',
            style: Type.body.soft(context),
          ),
        ],
        const SizedBox(height: 20),
        SlideToConfirm(
          label: flag == PlatformFlag.drill ? 'Slide to start' : 'Slide to close',
          doneLabel: flag == PlatformFlag.drill ? 'Started' : 'Closed',
          onConfirmed: () async {
            Navigator.pop(context, true);
            return true;
          },
        ),
      ],
    );
  }
}
