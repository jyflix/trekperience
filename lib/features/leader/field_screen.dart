import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/headcounts.dart';
import '../../data/store/incidents.dart';
import '../../data/store/room.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'every_minute.dart';
import 'field_tile.dart';
import 'leader_batches.dart';
import 'next_step.dart';
import 'protocol_sheet.dart';
import 'protocols.dart';
import 'raise_sheet.dart';

/// Every tool a leader reaches for on the trail, each in its own fixed place
/// and large enough for a glove. Each shows how far it has come, and the one
/// that is due now is yellow.
class FieldScreen extends StatelessWidget {
  const FieldScreen({super.key});

  @override
  Widget build(BuildContext context) => EveryMinute(
    builder: (context, ref, now) {
      final batch = ref.watch(currentBatchProvider);
      final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId));
      return TabPage(
        title: 'Field',
        lede: trek == null
            ? null
            : '${trek.name}, day ${batch!.dayNumberOn(now) ?? batch.days} of ${batch.days}',
        children: Ascend.all([
          if (batch == null)
            const _NoBatch()
          else ...[
            _GroupTools(batch: batch, now: now),
            const SizedBox(height: 12),
            _Raise(batch: batch, now: now),
          ],
          TrailRow(
            icon: Icons.call_outlined,
            title: 'Helplines',
            detail: 'Who answers, state by state',
            onTap: () => context.push(Routes.helplines),
          ),
          const SectionTitle('In your pocket', padding: EdgeInsets.only(top: 20, bottom: 12)),
          _Pocket(trekId: trek?.id),
          const SectionTitle('When it goes wrong', padding: EdgeInsets.only(top: 28, bottom: 2)),
          Text('On this phone, so it opens without a signal.', style: Type.small.soft(context)),
          const SizedBox(height: 12),
          RowGroup(
            children: [
              for (final protocol in Protocol.cards)
                TrailRow(
                  icon: protocol.icon,
                  title: protocol.title,
                  detail: protocol.gist,
                  onTap: () => showProtocol(context, protocol),
                ),
            ],
          ),
        ]),
      );
    },
  );
}

/// The four tools for the whole group.
class _GroupTools extends ConsumerWidget {
  const _GroupTools({required this.batch, required this.now});

  final Batch batch;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = ref.moment(batch);
    final round = moment.round, all = ref.watch(headsProvider(batch.id));
    final here = round.people.length;
    final counted = ref.watch(batchHeadcountsProvider(batch.id)).firstOrNull;
    final tomorrow = (batch.dayNumberOn(now) ?? batch.days) + 1;
    final told = briefingFor(tomorrow, now.dateOnly.plusDays(1), ref.watch(roomProvider(batch.id)));
    final step = nextStep(moment), due = step.kind;
    final tiles = [
      FieldTile(
        title: round.name,
        state: here == 0
            ? 'Nobody is here yet'
            : due == StepKind.see
            ? step.title
            : round.isComplete
            ? 'All $here done'
            : '${round.done} of $here done',
        isDue: due == StepKind.round || due == StepKind.see,
        sign: StonesSign([
          for (final one in round.people)
            one.now == null
                ? StoneState.bare
                : one.now!.needsAttention
                ? StoneState.flagged
                : StoneState.painted,
        ]),
        // Straight to whoever needs a second look.
        onTap: () => context.push(due == StepKind.see ? step.route! : Routes.health(batch.id)),
      ),
      FieldTile(
        title: 'Headcount',
        state: counted == null
            ? 'Not counted yet'
            : counted.everyoneHere
            ? 'All ${counted.total} in${counted.at.isSameDay(now) ? '' : ','} ${_at(counted.at)}'
            : '${nameList([for (final name in counted.missing) name.split(' ').first])} missing '
                  '${_at(counted.at)}',
        isDue: due == StepKind.headcount,
        sign: RingSign(total: counted?.total ?? here, missing: counted?.missing.length ?? here),
        onTap: () => context.push(Routes.headcount(batch.id)),
      ),
      FieldTile(
        title: 'Scan passes',
        state: here == all ? 'All $all are here' : '$here of $all are here',
        isDue: due == StepKind.checkIn,
        sign: PassSign(all == 0 ? 0 : here / all),
        onTap: () {
          // Whatever the Roster tab shows: here it is about this batch.
          ref.read(chosenBatchProvider.notifier).choose(batch.id);
          context.push(Routes.scan);
        },
      ),
      FieldTile(
        title: 'Briefing',
        state: tomorrow > batch.days
            ? 'This is the last day'
            : told == null
            ? 'Day $tomorrow is not written'
            : 'Day $tomorrow starts ${Format.time(told.start)}',
        isDue: due == StepKind.brief,
        sign: ClockSign(told?.start),
        onTap: () => context.push(Routes.briefing(batch.id)),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // With large letters one under the other, or the words would be cut.
        if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 290) {
          return Column(spacing: 12, children: tiles);
        }
        Widget pair(int i) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Expanded(child: tiles[i]),
              Expanded(child: tiles[i + 1]),
            ],
          ),
        );
        return Column(spacing: 12, children: [pair(0), pair(2)]);
      },
    );
  }

  String _at(DateTime at) => at.isSameDay(now) ? 'at ${Format.time(at)}' : Format.ago(at, now);
}

/// Help is one tap away, in the same place every time.
class _Raise extends ConsumerWidget {
  const _Raise({required this.batch, required this.now});

  final Batch batch;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final open = [
      for (final incident in ref.watch(visibleIncidentsProvider))
        if (incident.isOpen && incident.batchId == batch.id) incident,
    ];
    return Panel(
      color: c.dangerWash,
      onTap: () => raiseIncident(context, batch: batch),
      label: 'Raise an incident',
      child: Row(
        children: [
          Icon(Icons.emergency_rounded, size: 34, color: c.danger),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Raise an incident', style: Type.heading.copyWith(color: c.danger)),
                const SizedBox(height: 2),
                Text(
                  open.isEmpty
                      ? 'Somebody is hurt, unwell or missing'
                      : 'Already open: ${open.first.kind.label.toLowerCase()}, '
                            '${Format.ago(open.first.createdAt, now)}',
                  style: Type.small.ink(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Between batches there is nobody to count. The rest of the page still works.
class _NoBatch extends ConsumerWidget {
  const _NoBatch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(nextBatchProvider);
    final trek = next == null ? null : ref.watch(trekByIdProvider(next.trekId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('You are not out with a batch today', style: Type.title.ink(context)),
        const SizedBox(height: 6),
        Text(
          next == null || trek == null
              ? 'Health rounds, headcounts, passes and briefings appear here on the first morning '
                    'of a batch you lead.'
              : 'Health rounds, headcounts, passes and briefings appear here on '
                    '${Format.day(next.start)}, when people report for ${trek.name}.',
          style: Type.body.soft(context),
        ),
        if (next != null) ...[
          const SizedBox(height: 16),
          QuietButton(
            label: 'See who is coming',
            icon: Icons.groups_outlined,
            expand: true,
            onPressed: () {
              ref.read(chosenBatchProvider.notifier).choose(next.id);
              context.go(Routes.roster);
            },
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Tools that need nobody else.
class _Pocket extends StatelessWidget {
  const _Pocket({required this.trekId});

  final String? trekId;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final across = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 290 ? 2 : 4;
      const gap = 10.0;
      final width = (box.maxWidth - gap * (across - 1)) / across;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (icon, name, route) in [
            (Icons.flashlight_on_outlined, 'Lantern', Routes.lantern),
            (Icons.explore_outlined, 'Compass', Routes.compass),
            (Icons.landscape_outlined, 'Altitude', Routes.altitudeCheck),
            (Icons.nights_stay_outlined, 'Night sky', Routes.sky(trekId)),
          ])
            SizedBox(
              width: width,
              child: Pressable(
                onTap: () => context.push(route),
                depth: .05,
                label: name == 'Altitude' ? 'Altitude check' : name,
                focusRadius: Corners.cardAll,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 88),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                  decoration: BoxDecoration(
                    color: context.palette.sunken,
                    borderRadius: Corners.cardAll,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 30, color: context.palette.ink),
                      const SizedBox(height: 8),
                      Text(name, textAlign: TextAlign.center, style: Type.smallStrong.ink(context)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
