import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../common/announcement_banner.dart';
import '../../common/heights.dart';
import '../../common/help_button.dart';
import '../../common/open_route.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/notices.dart';
import '../../data/store/roster.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'group_hill.dart';
import 'leader_batches.dart';
import 'trail_day.dart';

/// "in 6 days", "tomorrow".
String inDays(int days) => switch (days) {
  0 => 'today',
  1 => 'tomorrow',
  _ => 'in $days days',
};

/// The bell, which every version of the home tab carries.
class LeaderBell extends ConsumerWidget {
  const LeaderBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => RoundAction(
    icon: Icons.notifications_none_rounded,
    label: 'Notifications',
    badge: ref.watch(unreadCountProvider),
    onScene: true,
    onPressed: () => context.push(Routes.notifications),
  );
}

/// A scene with a [GroupHill] for its near ridge.
class HillHeader extends StatelessWidget {
  const HillHeader({
    required this.trek,
    required this.now,
    required this.title,
    required this.detail,
    required this.hill,
    super.key,
  });

  final Trek trek;
  final DateTime now;
  final String title;
  final String? detail;
  final GroupHill? hill;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final height = math.min(392.0, screen.height * .5);
    return SceneHeader(
      scene: trek.scene,
      hour: now.hour + now.minute / 60,
      height: height,
      kicker: Text(Format.day(now)),
      title: title,
      detail: detail,
      actions: const [HelpButton(), LeaderBell()],
      foot: hill == null
          ? null
          : SizedBox(
              height: height * .56,
              // Out of the margins a header keeps around its foot: to both edges
              // of the screen, and down to the page.
              child: OverflowBox(
                minWidth: screen.width,
                maxWidth: screen.width,
                minHeight: height * .56 + 34,
                maxHeight: height * .56 + 34,
                alignment: Alignment.topCenter,
                child: hill,
              ),
            ),
    );
  }
}

/// Nobody is out, but there is a batch to come: who is going, and what nobody
/// has said yet.
class TodayAhead extends ConsumerWidget {
  const TodayAhead({required this.batch, required this.trek, required this.now, super.key});

  final Batch batch;
  final Trek trek;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final whole = TrailDay.whole(trek);
    final roster = ref.watch(rosterProvider(batch.id));
    final away = now.daysUntil(batch.start);
    final later = [
      for (final one in ref.watch(ledBatchesProvider))
        if (one.id != batch.id) one,
    ];
    return TabPage(
      header: HillHeader(
        trek: trek,
        now: now,
        title: trek.name,
        detail: 'You leave ${inDays(away)}, on ${Format.day(batch.start)}',
        hill: GroupHill(
          day: whole,
          km: 0,
          mark: whole.goal,
          hour: now.hour + now.minute / 60,
          walkers: [for (final entry in roster) (name: entry.participant.name, flagged: false)],
          bare: batch.offlineSeats,
          label:
              'The route of ${trek.name}. ${Format.plural(roster.length, 'person', 'people')} '
              'have booked in the app, ${batch.offlineSeats} outside it',
          onTap: () => openRoster(context, ref, batch),
        ),
      ),
      children: Ascend.all([
        const SizedBox(height: 6),
        const Announcements(),
        BatchOutlook(batch: batch, trek: trek),
        const SizedBox(height: 20),
        SunButton(label: 'Meet the group', onPressed: () => openRoster(context, ref, batch)),
        if (later.isNotEmpty) ...[
          const SectionTitle('After that'),
          for (final one in later) ComingBatch(batch: one, now: now),
        ],
      ]),
    );
  }
}

/// Shows [batch] in the Roster tab.
void openRoster(BuildContext context, WidgetRef ref, Batch batch) {
  ref.read(chosenBatchProvider.notifier).choose(batch.id);
  openRoute(context, Routes.roster);
}

/// What a leader has to know about a batch before it starts: whether the trek
/// can be walked, where to be, and what is still missing.
class BatchOutlook extends ConsumerWidget {
  const BatchOutlook({required this.batch, required this.trek, super.key});

  final Batch batch;
  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heads = ref.watch(headsProvider(batch.id)) + batch.offlineSeats;
    final gaps = ref.watch(batchGapsProvider(batch.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccessLines(trek),
        const SizedBox(height: 20),
        Text(
          '$heads of ${batch.capacity} seats are taken. You meet at ${batch.meetingPoint} at '
          '${Format.time(batch.reportsAt)}.',
          style: Type.body.ink(context),
        ),
        if (batch.note.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(batch.note, style: Type.body.soft(context)),
        ],
        const SizedBox(height: 18),
        for (final gap in gaps) _Line(icon: Icons.help_outline_rounded, text: gap),
        if (gaps.isEmpty)
          const _Line(
            icon: Icons.check_rounded,
            text: 'Every booking has an emergency contact, a health declaration and an ID.',
          ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 21, color: context.palette.inkSoft),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: Type.body.ink(context))),
      ],
    ),
  );
}

/// Whether a trek can be walked at all, and as of when. The note matters and can
/// be long, so it shows what decides, whole, and opens where it stands.
class AccessLines extends StatefulWidget {
  const AccessLines(this.trek, {super.key});

  final Trek trek;

  @override
  State<AccessLines> createState() => _AccessLinesState();
}

class _AccessLinesState extends State<AccessLines> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek, checked = DateTime.tryParse(widget.trek.checkedOn);
    final (:lead, :rest) = splitNote(trek.accessNote);
    return Pressable(
      onTap: rest.isEmpty ? null : () => setState(() => _open = !_open),
      depth: .008,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AccessSign(trek),
              if (checked != null)
                Text('Checked on ${Format.date(checked)}', style: Type.small.soft(context)),
            ],
          ),
          if (trek.accessNote.isNotEmpty) ...[
            const SizedBox(height: 10),
            Grow(
              alignment: Alignment.topLeft,
              child: HeightText(_open ? trek.accessNote : lead, style: Type.body.ink(context)),
            ),
            if (rest.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Text(
                  _open ? 'Show less' : 'Read all of it',
                  style: Type.smallStrong.copyWith(color: context.palette.sunInk),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A batch further off, as a milestone that says how many days are left. One that
/// has begun says so, while its leader is still out with another.
class ComingBatch extends ConsumerWidget {
  const ComingBatch({required this.batch, required this.now, this.onTap, super.key});

  final Batch batch;
  final DateTime now;

  /// Replaces opening its roster.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(batch.trekId));
    if (trek == null) return const SizedBox();
    final heads = ref.watch(headsProvider(batch.id)) + batch.offlineSeats;
    final days = now.daysUntil(batch.start);
    final begun = switch (days) {
      > 0 => '',
      _ when now.daysUntil(batch.end) < 0 => 'Over, and not closed yet. ',
      0 => 'Starts today. ',
      -1 => 'Began yesterday. ',
      _ => 'Began ${-days} days ago. ',
    };
    return TrailRow(
      leading: DaysStone(days: days),
      title: trek.name,
      detail:
          '$begun${Format.range(batch.start, batch.end)}, $heads of ${batch.capacity} seats taken'
          '${trek.isClosed ? '. ${trek.access.label}' : ''}',
      onTap: onTap ?? () => openRoster(context, ref, batch),
    );
  }
}

/// The days that are left, on a milestone, the way a road counts kilometres. At
/// none the road is being walked.
class DaysStone extends StatelessWidget {
  const DaysStone({required this.days, this.width = 46, super.key});

  final int days;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RoadStone(
      cap: Role.leader.cap,
      width: width,
      capShare: .3,
      planted: false,
      child: days <= 0
          ? const Icon(Icons.hiking_rounded, size: 26, color: StonePaint.ink)
          : Column(
              children: [
                Text('$days', style: Type.figure(24).copyWith(color: StonePaint.ink)),
                Text(
                  days == 1 ? 'day' : 'days',
                  style: Type.caption.copyWith(color: StonePaint.inkSoft, height: 1.1),
                ),
              ],
            ),
    ),
  );
}

/// No batch at all. Says how one comes about, and keeps the old ones in reach.
class TodayQuiet extends ConsumerWidget {
  const TodayQuiet({required this.now, super.key});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final past = ref.watch(pastBatchesProvider);
    // "Basic Mountaineering Course (BMC)" is BMC to everybody who leads.
    final papers = [
      for (final name in me?.certifications ?? const <String>[])
        RegExp(r'\(([^)]+)\)$').firstMatch(name)?.group(1) ?? name,
    ];
    return TabPage(
      header: SceneHeader(
        scene: Role.leader.scene,
        hour: now.hour + now.minute / 60,
        height: 300,
        kicker: Text(Format.day(now)),
        title: 'No batch ahead',
        detail: me == null ? null : 'Rest your knees, ${me.firstName}',
        actions: const [HelpButton(), LeaderBell()],
      ),
      children: Ascend.all([
        const SizedBox(height: 6),
        const Announcements(),
        Text(
          'Organisers give batches to leaders. When one picks you, its people and its days show up '
          'here, and you get a notice.',
          style: Type.body.ink(context),
        ),
        const SizedBox(height: 14),
        Text(
          papers.isEmpty
              ? 'They see your certificates and languages when they choose. Your profile has no '
                    'certificates yet.'
              : 'They see your certificates and languages when they choose. You have '
                    '${nameList(papers)}.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 20),
        SunButton(label: 'Look at your profile', onPressed: () => openRoute(context, Routes.you)),
        if (past.isNotEmpty) ...[
          const SectionTitle('You have led'),
          for (final batch in past) LedBatch(batch),
        ],
      ]),
    );
  }
}

/// A batch that is over.
class LedBatch extends ConsumerWidget {
  const LedBatch(this.batch, {this.onTap, super.key});

  final Batch batch;

  /// Replaces opening its roster.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(batch.trekId));
    final heads = ref.watch(headsProvider(batch.id)) + batch.offlineSeats;
    return TrailRow(
      leading: RoadStone(
        cap: Role.leader.cap,
        width: 46,
        capShare: .3,
        planted: false,
        child: Text(
          Format.monthShort(batch.start.month),
          style: Type.smallStrong.copyWith(color: StonePaint.ink),
        ),
      ),
      title: trek?.name ?? 'A trek that is no longer listed',
      detail: '${Format.date(batch.start)}, ${Format.plural(heads, 'person', 'people')}',
      onTap: onTap ?? () => openRoster(context, ref, batch),
    );
  }
}
