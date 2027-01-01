import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/seed/people.dart' show isSampleNumber;
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/health.dart';
import '../../data/store/roster.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'raise_sheet.dart';
import 'today_parts.dart';

/// Why somebody's health and numbers are not shown, or null when they are.
///
/// People tell a leader these things for the days of the trek. Once the batch
/// is over the leader has no more use for them.
String? closedBecause(Batch batch) => batch.isOver
    ? 'This trek is over. Health, blood groups and phone numbers were shared for the days on the '
          'trail, so they are closed again.'
    : null;

/// Everything a leader may know about one person on [batchId].
Future<void> showPerson(BuildContext context, String batchId, String participantId) =>
    showTrailSheet<void>(
      context,
      builder: (sheet) => _PersonCard(
        batchId: batchId,
        participantId: participantId,
        // The sheet closes first, and what follows belongs to the page below it.
        then: (next) {
          Navigator.of(sheet).pop();
          next(context);
        },
      ),
    );

class _PersonCard extends ConsumerWidget {
  const _PersonCard({required this.batchId, required this.participantId, required this.then});

  final String batchId;
  final String participantId;
  final void Function(void Function(BuildContext page) next) then;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(batchByIdProvider(batchId));
    final entry = [
      for (final one in ref.watch(rosterProvider(batchId)))
        if (one.participant.id == participantId) one,
    ].firstOrNull;
    if (batch == null || entry == null) {
      return Text('They are no longer on this batch.', style: Type.body.soft(context));
    }
    final person = entry.participant;
    final booker = ref.watch(userByIdProvider(entry.booking.userId));
    final closed = closedBecause(batch);
    final me = ref.watch(currentUserProvider)?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Avatar(initials: initialsOf(person.name), role: Role.member, size: 58),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(person.name, style: Type.title.ink(context))),
                  const SizedBox(height: 3),
                  Text(
                    [
                      '${person.age}',
                      if (!person.isSelf && booker != null) 'booked by ${booker.firstName}',
                      entry.booking.code,
                    ].join(', '),
                    style: Type.small.soft(context),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            entry.checkedIn
                ? const Tag('Checked in', tone: Tone.good, icon: Icons.check_rounded)
                : const Tag('Not here yet'),
            if (entry.booking.extras.offloading)
              const Tag('Offloading', icon: Icons.backpack_outlined),
          ],
        ),
        const SizedBox(height: 20),
        if (closed != null)
          Text(closed, style: Type.body.soft(context))
        else ...[
          _Health(batchId: batchId, entry: entry, booker: booker),
          const SizedBox(height: 18),
          _Calls(entry: entry, booker: booker),
          if (batch.leaderId == me) ...[
            const SizedBox(height: 18),
            if (batch.status == BatchStatus.onTrail && entry.checkedIn) ...[
              QuietButton(
                label: 'Check oxygen and pulse',
                icon: Icons.monitor_heart_outlined,
                expand: true,
                onPressed: () =>
                    then((page) => page.push('${Routes.health(batchId)}?person=$participantId')),
              ),
              const SizedBox(height: 10),
            ],
            QuietButton(
              label: 'Raise an incident',
              icon: Icons.emergency_outlined,
              danger: true,
              expand: true,
              onPressed: () => then((page) => raiseIncident(page, batch: batch, people: [person])),
            ),
          ],
        ],
      ],
    );
  }
}

/// Blood group, what they said about their health, and what was measured.
class _Health extends ConsumerWidget {
  const _Health({required this.batchId, required this.entry, required this.booker});

  final String batchId;
  final RosterEntry entry;
  final AppUser? booker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = entry.participant;
    final now = ref.watch(clockProvider)();
    final checks = [
      for (final reading in ref.watch(batchHealthProvider(batchId)))
        if (reading.participantId == person.id) reading,
    ];
    // The booker's own note is about themselves: what they wrote about the
    // people they brought stands with each of those.
    final note = (person.isSelf ? booker?.healthNote ?? '' : person.healthNote).trim();
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Figure(value: person.bloodGroup ?? 'Not known', label: 'Blood group'),
            ),
            if (checks.firstOrNull case final last?) ...[
              Expanded(
                child: Figure(
                  value: '${last.spo2}',
                  unit: '%',
                  label: 'Oxygen',
                  color: last.oxygenAsks ? c.danger : null,
                ),
              ),
              Expanded(
                child: Figure(
                  value: '${last.pulse}',
                  label: 'Pulse',
                  color: last.fastPulse ? c.danger : null,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Text(
          note.isNotEmpty
              ? '${person.isSelf ? '' : '${booker?.firstName} wrote: '}$note'
              : person.isSelf
              ? 'Declared nothing about their health.'
              : 'Nothing declared for them. Ask ${person.name.split(' ').first} yourself.',
          style: Type.body.ink(context),
        ),
        for (final check in checks.take(4))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    check.needsAttention ? Icons.flag_rounded : Icons.check_rounded,
                    size: 19,
                    color: check.needsAttention ? c.danger : c.inkSoft,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_when(check.at, now)} at ${ref.altitude(check.altitudeM)}: oxygen '
                        '${check.spo2}%, pulse ${check.pulse}'
                        '${check.score == null ? '' : ', symptoms ${check.score!.total} of 12'}',
                        style: Type.small.copyWith(color: c.ink),
                      ),
                      if (check.note.isNotEmpty) Text(check.note, style: Type.small.soft(context)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _when(DateTime at, DateTime now) =>
      '${at.isSameDay(now) ? 'Today' : Format.day(at)}, ${Format.time(at)},';
}

/// Their own number and who to tell. Friends on a booking share the contact of
/// the person who booked unless they have one of their own, and the card says
/// whose it is.
class _Calls extends StatelessWidget {
  const _Calls({required this.entry, required this.booker});

  final RosterEntry entry;
  final AppUser? booker;

  @override
  Widget build(BuildContext context) {
    final person = entry.participant;
    final own = person.isSelf ? null : person.emergency;
    final contact = own ?? booker?.emergency;
    final first = person.name.split(' ').first;
    return Column(
      children: [
        if (person.phone.isNotEmpty)
          CallRow(
            name: first,
            about: person.isSelf || booker == null || person.phone != booker!.phone
                ? person.phone
                : '${person.phone}, ${booker!.firstName}’s number',
            number: person.phone,
          ),
        if (contact != null && contact.phone.isNotEmpty)
          CallRow(
            name: contact.name,
            about: [
              if (contact.relation.isNotEmpty)
                '${contact.relation} of ${person.isSelf || own != null ? first : booker!.firstName}',
              contact.phone,
            ].join(', '),
            number: contact.phone,
          )
        else
          const TrailRow(
            icon: Icons.contact_phone_outlined,
            title: 'No emergency contact',
            detail: 'Ask for one before you walk.',
          ),
      ],
    );
  }
}

/// A person or a service and a button that opens the dialler with their number.
class CallRow extends StatelessWidget {
  const CallRow({required this.name, required this.about, required this.number, super.key});

  /// For a person, by [who] they are. Says so when nobody can be reached there.
  CallRow.of({required this.name, required String who, required this.number, super.key})
    : about = '$who, $number${isSampleNumber(number) ? '. $sampleNumberNote.' : ''}';

  final String name;

  /// Who it is and the number, as it is written.
  final String about;
  final String number;

  @override
  Widget build(BuildContext context) => TrailRow(
    icon: Icons.call_outlined,
    title: 'Call $name',
    detail: about,
    onTap: () => Outside.call(context, number),
  );
}
