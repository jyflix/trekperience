import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/open_route.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../data/store/notices.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'notice_look.dart';
import 'notice_row.dart';

/// Everything that happened while somebody was not looking, by day. What is new
/// has a sun up; reading it lets the sun go down.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Few notices need no filter.
  static const _many = 7;

  NoticeKind? _kind;

  /// The suns go down one after another when all of them are read at once.
  bool _all = false;

  void _read(Notice notice) {
    setState(() => _all = false);
    ref.read(noticesProvider.notifier).markRead(notice.id);
  }

  void _open(Notice notice) {
    _read(notice);
    if (notice.route case final route?) openRoute(context, route);
  }

  void _readAll() {
    Haptics.land();
    setState(() => _all = true);
    ref.read(noticesProvider.notifier).markAllRead();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider.select((user) => user?.id)) ?? '';
    final notices = ref.watch(myNoticesProvider);
    final now = ref.watch(clockProvider)();
    final kinds = {for (final notice in notices) notice.kind}.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final filters = notices.length >= _many && kinds.length > 1;
    final kind = filters && kinds.contains(_kind) ? _kind : null;
    final shown = [
      for (final notice in notices)
        if (kind == null || notice.kind == kind) notice,
    ];
    final incidents = {
      for (final incident in ref.watch(visibleIncidentsProvider))
        Routes.incident(incident.id): incident,
    };
    final posts = {for (final post in ref.watch(postsProvider)) Routes.post(post.id): post};
    final urgent = _stillOpen(shown, incidents);
    final sections = [
      if (urgent.isNotEmpty) ('Still open', urgent),
      ..._byDay([
        for (final notice in shown)
          if (!urgent.contains(notice)) notice,
      ], now),
    ];
    var order = 0;
    final rows = [
      if (notices.isEmpty)
        Padding(
          padding: Space.pageOf(context),
          child: EmptyState(
            title: 'Nothing yet',
            message:
                'News about your trips, your batch and your posts comes here. '
                'Notices stay, so you can read them again.',
          ),
        )
      else ...[
        _NewCount(count: ref.watch(unreadCountProvider), onReadAll: _readAll),
        if (filters)
          _Kinds(kinds: kinds, picked: kind, onPick: (kind) => setState(() => _kind = kind)),
        for (final (heading, notices) in sections) ...[
          Padding(
            padding: Space.pageOf(context).copyWith(top: 26, bottom: 4),
            child: Semantics(header: true, child: Text(heading, style: Type.heading.ink(context))),
          ),
          for (final notice in notices)
            Ascend(
              key: ValueKey((kind, notice.id)),
              order: order++,
              child: NoticeRow(
                notice: notice,
                look: NoticeLook.of(
                  notice,
                  incident: incidents[notice.route],
                  post: posts[notice.route],
                ),
                isNew: !notice.isReadBy(me),
                when: switch (Format.time(notice.at)) {
                  _ when notice.at.isSameDay(now) => Format.ago(notice.at, now),
                  // Away from its day, so it brings the day along.
                  final time when notices == urgent => '${_dayOf(notice.at, now)} at $time',
                  final time => time,
                },
                wait: _all ? Duration(milliseconds: 90 * order.clamp(1, 10)) : Duration.zero,
                onOpen: () => _open(notice),
                onRead: () => _read(notice),
              ),
            ),
        ],
      ],
    ];
    return TrailPage(title: 'Notifications', padding: EdgeInsets.zero, children: rows);
  }

  /// The latest word on every incident that nobody has closed yet, read or not:
  /// reading about somebody in trouble does not get them out of it.
  static List<Notice> _stillOpen(List<Notice> notices, Map<String, Incident> incidents) {
    final seen = <String>{};
    return [
      for (final notice in notices)
        if (incidents[notice.route] case Incident(:final id, isOpen: true) when seen.add(id))
          notice,
    ];
  }

  static List<(String, List<Notice>)> _byDay(List<Notice> notices, DateTime now) {
    final days = <(String, List<Notice>)>[];
    for (final (i, notice) in notices.indexed) {
      if (i == 0 || !notices[i - 1].at.isSameDay(notice.at)) {
        days.add((_dayOf(notice.at, now), []));
      }
      days.last.$2.add(notice);
    }
    return days;
  }

  static String _dayOf(DateTime at, DateTime now) => switch (at.daysUntil(now)) {
    <= 0 => 'Today',
    1 => 'Yesterday',
    _ => at.year == now.year ? Format.day(at) : Format.date(at),
  };
}

class _NewCount extends StatelessWidget {
  const _NewCount({required this.count, required this.onReadAll});

  final int count;
  final VoidCallback onReadAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          if (count == 0)
            Text('You have read everything.', style: Type.body.soft(context))
          else
            RollingNumber(
              count,
              style: Type.figure(34, weight: 680).ink(context),
              suffix: ' new',
              suffixStyle: Type.figure(22, weight: 560).soft(context),
              semanticsLabel: '$count new',
            ),
          if (count > 0) QuietButton(label: 'Mark all as read', onPressed: onReadAll),
        ],
      ),
    ),
  );
}

class _Kinds extends StatelessWidget {
  const _Kinds({required this.kinds, required this.picked, required this.onPick});

  final List<NoticeKind> kinds;
  final NoticeKind? picked;
  final ValueChanged<NoticeKind?> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: Space.pageOf(context).copyWith(top: 16),
    child: Row(
      children: [
        for (final kind in [null, ...kinds]) ...[
          if (kind != null) const SizedBox(width: 8),
          PickChip(
            label: kind?.plural ?? 'All',
            icon: kind?.icon,
            picked: kind == picked,
            onTap: () => onPick(kind),
          ),
        ],
      ],
    ),
  );
}
