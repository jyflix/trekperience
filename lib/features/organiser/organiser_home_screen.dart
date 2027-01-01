import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/announcement_banner.dart';
import '../../common/help_button.dart';
import '../../common/open_route.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../data/store/revenue.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'batch_sheet.dart';
import 'departures.dart';
import 'earnings.dart';
import 'first_batch.dart';
import 'needs.dart';
import 'on_trail.dart';
import 'season_stones.dart';

/// The organiser's morning: what needs them, how the coming weeks are selling,
/// who is out on the mountain and what the month has brought in.
class OrganiserHomeScreen extends ConsumerWidget {
  const OrganiserHomeScreen({super.key});

  /// How far ahead the stones reach.
  static const _weeks = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final now = ref.watch(clockProvider)();
    final all = ref.watch(departuresProvider);
    final out = [
      for (final d in all)
        if (d.isOut) d,
    ];
    final ahead = [
      for (final d in all)
        if (d.isAhead && now.daysUntil(d.batch.start) >= 0) d,
    ];
    final shown = out.firstOrNull ?? ahead.firstOrNull;
    final unread = ref.watch(unreadCountProvider);
    final hello = '${Format.greeting(now)}, ${me?.firstName ?? 'there'}';

    return TabPage(
      header: SceneHeader(
        scene: shown?.trek.scene ?? Role.organiser.scene,
        hour: now.hour + now.minute / 60,
        height: 268,
        trekker: switch (out.firstOrNull) {
          null => null,
          final d => ((d.batch.dayNumberOn(now) ?? d.batch.days) - .5) / d.batch.days,
        },
        kicker: me?.company == null ? null : Text(hello),
        title: me?.company ?? hello,
        detail: _today(out, ahead, now),
        actions: [
          const HelpButton(),
          RoundAction(
            icon: Icons.notifications_none_rounded,
            label: 'Notifications',
            badge: unread,
            onScene: true,
            onPressed: () => context.push(Routes.notifications),
          ),
        ],
      ),
      slivers: [
        for (final part in Ascend.all([
          const _Inset(child: Announcements()),
          if (all.isEmpty)
            const _Inset(child: FirstBatch())
          else ...[
            const _Inset(child: _Needs()),
            _Ahead(ahead: ahead, now: now),
            if (out.isNotEmpty)
              _Inset(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle('On the trail now'),
                    for (final (i, d) in out.indexed) ...[
                      if (i > 0) const SizedBox(height: 12),
                      OnTrailCard(departure: d, onOpen: () => showBatch(context, d.batch.id)),
                    ],
                  ],
                ),
              ),
            const _Inset(child: _Earnings()),
          ],
        ]))
          SliverToBoxAdapter(child: part),
      ],
    );
  }

  /// Who is out today, or who goes next.
  static String? _today(List<Departure> out, List<Departure> ahead, DateTime now) {
    if (out.length > 1) return '${out.length} batches are on the trail';
    if (out.firstOrNull case final d?) {
      final day = d.batch.dayNumberOn(now);
      return day == null
          ? '${d.trek.name} should be back'
          : '${d.trek.name}, day $day of ${d.batch.days}';
    }
    if (ahead.firstOrNull case final d?) {
      return '${d.trek.name} leaves ${whenInWords(now.daysUntil(d.batch.start))}';
    }
    return null;
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: Space.pageOf(context), child: child);
}

/// What to do, then what is somebody else's turn.
class _Needs extends ConsumerWidget {
  const _Needs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final needs = ref.watch(needsProvider);
    final mine = [
      for (final need in needs)
        if (!need.kind.isWaiting) need,
    ];
    final waiting = [
      for (final need in needs)
        if (need.kind.isWaiting) need,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          mine.isEmpty ? 'Nothing needs you right now' : 'Needs you today',
          padding: const EdgeInsets.only(top: 8, bottom: 12),
        ),
        if (mine.isNotEmpty)
          RowGroup(children: [for (final need in mine) _NeedRow(need)])
        // While nothing can be sold, nobody was asked to fill a batch.
        else if (!waiting.any((need) => need.kind == NeedKind.stopped))
          Text(
            'Every batch that leaves soon has a leader and people on it.',
            style: Type.body.soft(context),
          ),
        if (waiting.isNotEmpty) ...[
          const SizedBox(height: 18),
          for (final need in waiting) _NeedRow(need),
        ],
      ],
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow(this.need);

  final Need need;

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = switch (need.kind) {
      NeedKind.incident => (Icons.emergency_outlined, Tone.danger),
      NeedKind.closed => (Icons.block_rounded, Tone.danger),
      NeedKind.overdue => (Icons.flag_outlined, Tone.warn),
      NeedKind.leader => (Icons.person_search_outlined, Tone.warn),
      NeedKind.empty => (Icons.event_seat_outlined, Tone.warn),
      NeedKind.refused => (Icons.edit_note_rounded, Tone.warn),
      NeedKind.stopped => (Icons.pause_circle_outline_rounded, Tone.warn),
      NeedKind.inReview => (Icons.hourglass_empty_rounded, Tone.plain),
      NeedKind.payout => (Icons.account_balance_outlined, Tone.plain),
    };
    final (wash, ink) = tone.of(context.palette);
    return TrailRow(
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: wash, shape: BoxShape.circle),
        child: Icon(icon, size: 21, color: ink),
      ),
      title: need.title,
      detail: need.detail,
      onTap: () => switch (need.batchId) {
        final id? => showBatch(context, id),
        null => openRoute(context, need.route),
      },
    );
  }
}

class _Ahead extends StatelessWidget {
  const _Ahead({required this.ahead, required this.now});

  final List<Departure> ahead;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final soon = [
      for (final d in ahead)
        if (now.daysUntil(d.batch.start) <= OrganiserHomeScreen._weeks * 7) d,
    ];
    // Out of season the next batches may be months off. Show them all the same.
    final stones = soon.isEmpty ? ahead.take(3).toList() : soon;
    final later = ahead.length - stones.length;
    final sold = soon.fold(0, (sum, d) => sum + d.sold);
    final seats = soon.fold(0, (sum, d) => sum + d.batch.capacity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Inset(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                'Coming up',
                padding: const EdgeInsets.only(top: 30, bottom: 4),
                action: 'New batch',
                onAction: () => context.push(Routes.newBatch),
              ),
              Text(
                ahead.isEmpty
                    ? 'No dates are open. Nobody can book with you until there is one.'
                    : soon.isEmpty
                    ? 'Nothing leaves in the next $_weeksInWords. These are next.'
                    : '$sold of $seats seats sold for the next $_weeksInWords.',
                style: Type.body.soft(context),
              ),
            ],
          ),
        ),
        if (stones.isNotEmpty) ...[
          const SizedBox(height: 14),
          SeasonStones(
            departures: stones,
            onOpen: (d) => showBatch(context, d.batch.id),
            more: later > 0 ? '$later more later' : 'All batches',
            onMore: () => context.go(Routes.batches),
          ),
        ],
      ],
    );
  }

  static const _weeksInWords = '${OrganiserHomeScreen._weeks} weeks';
}

class _Earnings extends ConsumerWidget {
  const _Earnings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(booksProvider).bookings;
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Taken in ${Format.month(now.month)}',
          action: 'Payouts',
          onAction: () => context.push(Routes.payouts),
        ),
        Panel(
          child: EarningsRace(bookings: bookings, now: now),
        ),
        const SizedBox(height: 10),
        Text('After refunds, without GST.', style: Type.small.soft(context)),
      ],
    );
  }
}
