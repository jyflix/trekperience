import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/stamp_art.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/guard.dart';
import '../../data/store/journal.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'journal_skyline.dart';
import 'skyline.dart';
import 'write_down_sheet.dart';

/// Every trek they have walked: first as a line of hills, then as a list.
class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walks = <Walk>[
      for (final log in ref.watch(myLogsProvider))
        (log: log, trek: ref.watch(trekByIdProvider(log.trekId))),
    ];
    final guard = ref.watch(guardProvider);
    final canAdd = guard.can(Permission.trackTreks);
    final years = {for (final walk in walks) walk.log.startedAt.year};
    return TrailPage(
      title: 'Journal',
      padding: EdgeInsets.zero,
      actions: [
        if (canAdd && walks.isNotEmpty)
          RoundAction(
            icon: Icons.add_rounded,
            label: 'Write down a trek',
            onPressed: () => writeDownTrek(context),
          ),
      ],
      children: [
        if (walks.isEmpty) _Empty(role: guard.role, canAdd: canAdd),
        if (walks.any((walk) => !walk.log.simulated)) JournalSkyline(walks: walks),
        for (final year in years) ...[
          Padding(padding: Space.pageOf(context), child: SectionTitle('$year')),
          Padding(
            padding: Space.pageOf(context),
            child: RowGroup(
              children: [
                for (final walk in walks)
                  if (walk.log.startedAt.year == year) _WalkRow(walk),
              ],
            ),
          ),
        ],
        if (canAdd && walks.isNotEmpty)
          Padding(
            padding: Space.pageOf(context).copyWith(top: 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Did you trek before you had the app? Those treks belong here too.',
                  style: Type.body.soft(context),
                ),
                const SizedBox(height: 14),
                QuietButton(
                  label: 'Write down a trek',
                  icon: Icons.edit_note_rounded,
                  onPressed: () => writeDownTrek(context),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WalkRow extends ConsumerWidget {
  const _WalkRow(this.walk);

  final Walk walk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = walk.log, trek = walk.trek;
    final expedition = ref.watch(passportProvider).expeditionOf(log.id);
    final stampedBy = expedition?.stampedBy;
    final facts = [
      Format.day(log.startedAt),
      Format.km(log.distanceKm),
      ref.altitude(log.maxAltitudeM),
    ].join(', ');
    return TrailRow(
      leading: ExcludeSemantics(
        child: SizedBox.square(
          dimension: 54,
          child: trek != null && stampedBy?.id == log.id
              ? StampTile(trek: trek, date: log.startedAt)
              : Icon(
                  log.simulated
                      ? Icons.weekend_outlined
                      : log.finished
                      ? Icons.hiking_rounded
                      : Icons.u_turn_left_rounded,
                  color: context.palette.inkSoft,
                ),
        ),
      ),
      title: trek?.name ?? 'A trek that is gone',
      detail: switch (log) {
        TrekLog(simulated: true) => '$facts\nPlayed on the sofa, so it does not count',
        TrekLog(finished: false) => '$facts\nTurned back',
        _ when expedition == null => '$facts\nOver before the first steps',
        // What a batch or a memory wrote down beside a recording is all of it.
        _ when log.viaLive && stampedBy?.id != log.id => '$facts\nA part of the trek',
        _ => facts,
      },
      onTap: () => context.push(Routes.journalEntry(log.id)),
    );
  }
}

/// Nothing walked yet. What to do about it depends on the role.
class _Empty extends StatelessWidget {
  const _Empty({required this.role, required this.canAdd});

  final Role role;
  final bool canAdd;

  @override
  Widget build(BuildContext context) {
    final (message, action, onAction) = switch (role) {
      _ when canAdd => (
        'Track a walk and it becomes a hill here, in its true shape. You can also write down the '
            'treks you did before.',
        'Write down a trek',
        () => writeDownTrek(context),
      ),
      Role.explorer => (
        'Every trek you walk becomes a hill here. First get trail-ready, which takes four short '
            'steps.',
        'Get trail-ready',
        () => context.push(Routes.trailReady),
      ),
      Role.member || Role.leader => ('Every trek you walk becomes a hill here.', null, null),
      _ => (
        'Members and leaders keep a journal of their treks. You are signed in for the other side '
            'of the work.',
        null,
        null,
      ),
    };
    return Padding(
      padding: Space.pageOf(context),
      child: EmptyState(
        title: 'No hills yet',
        message: message,
        action: action,
        onAction: onAction,
      ),
    );
  }
}
