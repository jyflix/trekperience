import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/seed/people.dart' show isSampleNumber;
import '../../data/store/clock.dart';
import '../../data/store/roster.dart';
import '../../domain/domain.dart';
import 'desk_data.dart';
import 'mini_stone.dart';

/// A batch that is out: everyone on it as a small stone, and what the leader
/// last reported about them.
class TrailCard extends ConsumerWidget {
  const TrailCard(this.trail, {super.key});

  final TrailBatch trail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final now = ref.watch(clockProvider)();
    final round = trail.healthRound;
    final count = trail.headcount;
    final flagged = trail.flagged;
    final leader = trail.leader;
    final missing = trail.batch.status == BatchStatus.onTrail ? trail.people - trail.checkedIn : 0;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trail.trek.name, style: Type.title.ink(context)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (trail.day case final day?)
                          'Day $day of ${trail.batch.days}'
                        else
                          'Should be back since ${Format.day(trail.batch.end)}',
                        if (leader != null) 'led by ${leader.name}' else 'without a leader',
                      ].join(', '),
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
              if (leader != null && leader.phone.isNotEmpty) ...[
                const SizedBox(width: 12),
                RoundAction(
                  icon: Icons.call_outlined,
                  label: 'Call ${leader.name}, ${leader.phone}',
                  // An icon has no room to say it beforehand.
                  onPressed: () => isSampleNumber(leader.phone)
                      ? showToast(
                          context,
                          '${leader.firstName} is a sample person. This number cannot ring.',
                          icon: Icons.phone_disabled_outlined,
                        )
                      : Outside.call(context, leader.phone),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          PeopleStrip(trail),
          const SizedBox(height: 16),
          _Report(
            icon: Icons.monitor_heart_outlined,
            text: round == null
                ? 'No health round yet'
                : 'Health round ${whenWords(round.at, now)}: '
                      '${round.done >= round.of ? 'all ${round.done} who checked in' : '${round.done} of ${round.of} seen'}',
            tone: round == null || round.done < round.of ? c.warn : null,
          ),
          _Report(
            icon: Icons.groups_outlined,
            text: switch (count) {
              null => 'No headcount yet',
              _ when count.everyoneHere =>
                'Headcount ${whenWords(count.at, now)}: all ${count.total} there',
              _ =>
                'Headcount ${whenWords(count.at, now)}: '
                    'missing ${count.missing.join(', ')}',
            },
            tone: switch (count) {
              null => c.warn,
              _ when !count.everyoneHere => c.danger,
              _ => null,
            },
          ),
          if (missing > 0)
            _Report(
              icon: Icons.how_to_reg_outlined,
              text: '${Format.plural(missing, 'person has', 'people have')} not checked in',
              tone: c.warn,
            ),
          for (final entry in flagged) _Flagged(entry),
        ],
      ),
    );
  }
}

/// "at 7:32 am", "yesterday at 5:40 pm", "on Thu, 7 Jan at 5:40 pm".
String whenWords(DateTime at, DateTime now) => switch (at.daysUntil(now)) {
  0 => 'at ${Format.time(at)}',
  1 => 'yesterday at ${Format.time(at)}',
  _ => 'on ${Format.day(at)} at ${Format.time(at)}',
};

class _Report extends StatelessWidget {
  const _Report({required this.icon, required this.text, this.tone});

  final IconData icon;
  final String text;

  /// Set when it is not as it should be.
  final Color? tone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: tone ?? context.palette.inkSoft),
        const SizedBox(width: 11),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              text,
              style: tone == null ? Type.small.ink(context) : Type.smallStrong.tint(tone!),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Somebody whose last reading asks for another look: the numbers a doctor on
/// the phone would ask for, and nothing else.
class _Flagged extends ConsumerWidget {
  const _Flagged(this.entry);

  final RosterEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final reading = entry.latest!;
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 20, color: c.danger),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Look at ${entry.participant.name} again',
                  style: Type.bodyStrong.copyWith(color: c.danger, height: 1.25),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    'Oxygen ${reading.spo2}%',
                    'pulse ${reading.pulse}',
                    'at ${ref.altitude(reading.altitudeM)}',
                    if (reading.score case final score? when score.hasAms)
                      'altitude score ${score.severity.label.toLowerCase()}',
                  ].join(', '),
                  style: Type.small.ink(context),
                ),
                const SizedBox(height: 2),
                Text('A flag, not a diagnosis', style: Type.small.soft(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Everyone on a batch as a stone: painted once they have checked in, red when
/// they need another look.
class PeopleStrip extends StatelessWidget {
  const PeopleStrip(this.trail, {super.key});

  final TrailBatch trail;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final flagged = trail.flagged.length;
    final well = trail.checkedIn - trail.flagged.where((entry) => entry.checkedIn).length;
    final bare = (trail.people - flagged - well).clamp(0, 200);
    return Semantics(
      label:
          '${Format.plural(trail.people, 'person', 'people')}, ${trail.checkedIn} checked in'
          '${flagged == 0 ? '' : ', $flagged to look at again'}',
      child: Wrap(
        spacing: 5,
        runSpacing: 6,
        children: [
          for (var i = 0; i < flagged; i++) MiniStone(cap: c.danger),
          for (var i = 0; i < well; i++) MiniStone(cap: Role.leader.cap),
          for (var i = 0; i < bare; i++) const MiniStone(),
        ],
      ),
    );
  }
}
