import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/review_sheet.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/pick_day.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/journal.dart';
import '../../data/store/reviews.dart';
import '../../domain/domain.dart';

/// Where an entry leads: the walk again, the certificate, the review.
class EntryLinks extends ConsumerWidget {
  const EntryLinks({required this.log, required this.trek, super.key});

  final TrekLog log;
  final Trek? trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = this.trek;
    if (trek == null) return const SizedBox.shrink();
    final guard = ref.watch(guardProvider);
    final mine = ref
        .watch(reviewsForProvider(trek.id))
        .where((review) => review.authorId == log.userId)
        .firstOrNull;
    final canWrite = !(guard.user?.suspended ?? true);
    final isDone = ref.watch(passportProvider).expeditionOf(log.id)?.isDone ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: RowGroup(
        children: [
          TrailRow(
            icon: Icons.play_circle_outline_rounded,
            title: 'Replay the walk',
            detail: 'From the first step to the last, sped up',
            onTap: () => context.push(Routes.recap(log.id)),
          ),
          if (isDone)
            TrailRow(
              icon: Icons.workspace_premium_outlined,
              title: 'Certificate',
              detail: 'A keepsake with your name on it',
              onTap: () => context.push(Routes.certificate(log.id)),
            ),
          if (!log.simulated && guard.can(Permission.reviewTreks))
            TrailRow(
              icon: mine == null ? Icons.star_outline_rounded : Icons.star_rounded,
              title: mine == null ? 'Review this trek' : 'Your review',
              detail: mine == null
                  ? 'Tell the next person what to expect'
                  : '${Format.plural(mine.rating, 'star')}'
                        '${mine.text.isEmpty ? '' : '. ${mine.text}'}',
              onTap: () => showReviewSheet(context, trek, mine: mine),
            ),
          TrailRow(
            icon: Icons.terrain_rounded,
            title: 'The trek',
            detail: 'Access today, dates and the route',
            onTap: () => context.push(Routes.trek(trek.id)),
          ),
          // What the phone recorded has its own clock.
          if (canWrite && !log.viaLive && !log.simulated)
            TrailRow(
              icon: Icons.event_outlined,
              title: 'First day',
              detail: '${Format.date(log.startedAt)}. Tap to correct it',
              onTap: () => _changeDay(context, ref),
            ),
        ],
      ),
    );
  }

  Future<void> _changeDay(BuildContext context, WidgetRef ref) async {
    final today = ref.read(todayProvider);
    final day = await pickDay(
      context,
      question: 'When did you start?',
      from: DateTime(1970),
      until: today,
      today: today,
      picked: log.startedAt,
    );
    if (day == null || !context.mounted) return;
    final was = log.startedAt;
    final at = DateTime(day.year, day.month, day.day, was.hour, was.minute);
    final now = ref.read(clockProvider)();
    attemptDo(
      context,
      () => ref
          .read(journalProvider.notifier)
          .update(log.id, (log) => log.copyWith(startedAt: at.isAfter(now) ? now : at)),
    );
  }
}
