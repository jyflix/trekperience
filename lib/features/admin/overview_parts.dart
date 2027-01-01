import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/audit.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../data/store/posts.dart';
import '../../data/store/revenue.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'flag_words.dart';
import 'pulse.dart';

/// What is waiting for an admin: how much, and for how long.
class WaitingList extends ConsumerWidget {
  const WaitingList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final approvals = ref.watch(pendingApprovalsProvider);
    final reported = ref.watch(reportedPostsProvider);
    final now = ref.watch(clockProvider)();
    if (approvals.isEmpty && reported.isEmpty) {
      return Row(
        children: [
          Icon(Icons.check_rounded, color: context.palette.good, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text('Nothing is waiting for you.', style: Type.body.ink(context))),
        ],
      );
    }
    return RowGroup(
      children: [
        if (approvals.isNotEmpty)
          _Waiting(
            count: approvals.length,
            title: approvals.length == 1 ? 'approval' : 'approvals',
            detail: _age(approvals.first.submittedAt, now, alone: approvals.length == 1),
            onTap: () => context.go(Routes.approvals),
          ),
        if (reported.isNotEmpty)
          _Waiting(
            count: reported.length,
            title: reported.length == 1 ? 'reported post' : 'reported posts',
            detail: _reports(reported),
            onTap: () => context.push(Routes.moderation),
          ),
      ],
    );
  }

  static String _age(DateTime since, DateTime now, {required bool alone}) {
    final days = since.daysUntil(now);
    final wait = switch (days) {
      0 => 'since ${Format.time(since)} today',
      1 => 'since yesterday',
      _ => 'for $days days',
    };
    return alone ? 'Waiting $wait' : 'The oldest has waited $wait';
  }

  static String _reports(List<Post> posts) {
    final most = Format.plural(posts.first.reports.length, 'person', 'people');
    return posts.length == 1 ? 'Reported by $most' : 'One was reported by $most';
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting({
    required this.count,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final int count;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: TrailRow(
      leading: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 34),
        child: Text('$count', style: Type.figure(34, weight: 680).ink(context)),
      ),
      title: title,
      detail: detail,
      onTap: onTap,
    ),
  );
}

/// Three numbers that say how the platform is doing, each with its direction
/// in words.
class PulseFigures extends ConsumerWidget {
  const PulseFigures({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final books = ref.watch(booksProvider);
    return Column(
      children: [
        for (final (i, (label, trend)) in [
          ('people on the trail', onTheTrail(books.batches, books.bookings, now)),
          ('bookings in the last 7 days', bookedLately(books.bookings, now)),
          ('new accounts in the last 7 days', joinedLately(ref.watch(usersProvider), now)),
        ].indexed) ...[
          if (i > 0) const SizedBox(height: 20),
          _PulseRow(label: label, trend: trend),
        ],
      ],
    );
  }
}

class _PulseRow extends StatelessWidget {
  const _PulseRow({required this.label, required this.trend});

  final String label;
  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35).scale(1);
    return MergeSemantics(
      child: Row(
        children: [
          SizedBox(
            width: 74 * scale,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: RollingNumber(
                trend.now,
                from: 0,
                style: Type.figure(46, weight: 680).ink(context),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Type.bodyStrong.copyWith(color: context.palette.ink, height: 1.25),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      switch (trend.change) {
                        0 => Icons.trending_flat_rounded,
                        > 0 => Icons.trending_up_rounded,
                        _ => Icons.trending_down_rounded,
                      },
                      size: 17,
                      color: context.palette.inkSoft,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(trend.words, style: Type.small.soft(context))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the whole platform took in each month.
class MonthlyTakings extends ConsumerWidget {
  const MonthlyTakings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final months = revenueByMonth(ref.watch(booksProvider).bookings, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ColumnChart(
          bars: [
            for (final month in months)
              (
                label: Format.monthShort(month.month.month),
                value: month.amountInr.toDouble(),
                display: Format.inrShort(month.amountInr),
              ),
          ],
          highlight: months.length - 1,
          semanticsLabel:
              'Takings by month: ${[for (final month in months) '${Format.month(month.month.month)} ${Format.inr(month.amountInr)}'].join(', ')}',
        ),
        const SizedBox(height: 10),
        Text(
          'All organisers together, by the day people booked, without GST. '
          '${Format.month(now.month)} is not over yet. In this demo no money moves.',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}

/// The rooms that have no tab of their own, each saying how things stand
/// inside.
class AdminRooms extends ConsumerWidget {
  const AdminRooms({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final showing = ref.watch(announcementsProvider).where((item) => item.active).length;
    final hidden = ref.watch(hiddenPostsProvider).length;
    final flags = ref.watch(flagsProvider);
    final changed = PlatformFlag.values.where((flag) => !flag.isUsual(flags)).length;
    final last = ref.watch(auditProvider).firstOrNull;
    return RowGroup(
      children: [
        TrailRow(
          icon: Icons.campaign_outlined,
          title: 'Tell everyone',
          detail: showing == 0
              ? 'No banner is up'
              : '${Format.plural(showing, 'banner')} on people’s home',
          onTap: () => context.push(Routes.broadcast),
        ),
        TrailRow(
          icon: Icons.local_fire_department_outlined,
          title: 'Campfire posts',
          detail: hidden == 0 ? 'None taken down' : '${Format.plural(hidden, 'post')} taken down',
          onTap: () => context.push(Routes.moderation),
        ),
        TrailRow(
          icon: Icons.tune_rounded,
          title: 'Controls',
          detail: changed == 0
              ? 'Booking, campfire and sign-ups are open'
              : '$changed of ${PlatformFlag.values.length} not as usual',
          onTap: () => context.push(Routes.controls),
        ),
        TrailRow(
          icon: Icons.menu_book_outlined,
          title: 'Record',
          detail: last == null
              ? 'Nothing written down yet'
              : '${last.text}, ${Format.ago(last.at, now)}',
          onTap: () => context.push(Routes.audit),
        ),
      ],
    );
  }
}
