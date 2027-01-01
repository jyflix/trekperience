import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/fix_words.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/catalog/helplines_data.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/seed/people.dart' show isSampleNumber;
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/roster.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'health_rounds.dart';
import 'incident_words.dart';
import 'person_sheet.dart';
import 'protocol_sheet.dart';
import 'protocols.dart';
import 'today_parts.dart' show initialsOf;

/// Everything after the call, oldest first, each with the cap of whoever wrote
/// it.
class IncidentLog extends StatelessWidget {
  const IncidentLog({required this.incident, required this.onNote, super.key});

  final Incident incident;

  /// Null when nothing can be added.
  final VoidCallback? onNote;

  @override
  Widget build(BuildContext context) {
    final after = incident.events.skip(1).toList();
    if (after.isEmpty && onNote == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (after.isNotEmpty) const SectionTitle('Since then'),
        Grow(
          duration: Motion.settle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, event) in after.indexed)
                Ascend(
                  key: ValueKey(i),
                  child: _LogLine(event, call: incident),
                ),
            ],
          ),
        ),
        if (onNote case final write?) ...[
          SizedBox(height: after.isEmpty ? 18 : 4),
          Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(
              label: 'Add a note',
              icon: Icons.edit_note_rounded,
              onPressed: write,
            ),
          ),
        ],
      ],
    );
  }
}

class _LogLine extends StatelessWidget {
  const _LogLine(this.event, {required this.call});

  final IncidentEvent event;
  final Incident call;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final status = event.status;
    final wordless = status != null && event.text == status.label;
    final when = event.at.isSameDay(call.createdAt)
        ? Format.time(event.at)
        : '${Format.day(event.at)}, ${Format.time(event.at)}';
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RoadStone(
              cap: event.byRole.cap,
              width: 26,
              height: 36,
              onCap: status == null ? null : Icon(status.icon, size: 12, color: event.byRole.onCap),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    wordless ? status.stone : event.text,
                    style: (status == null ? Type.body : Type.bodyStrong).copyWith(color: c.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${status == null || wordless ? '' : '${status.stone}: '}${event.byName}, '
                    '${event.byRole.label.toLowerCase()}, $when',
                    style: Type.small.soft(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The people to speak to: whoever it is about, whoever called, and who waits
/// for them at home.
class IncidentPeople extends ConsumerWidget {
  const IncidentPeople(this.incident, {super.key});

  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)?.id;
    final standing = ref.watch(standingProvider(incident.id));
    final batchId = incident.batchId;
    final batch = batchId == null ? null : ref.watch(batchByIdProvider(batchId));
    final closed = batch == null ? null : closedBecause(batch);
    final about = ref.watch(aboutProvider(incident.id));
    final caller = ref.watch(userByIdProvider(incident.reporterId));
    final leaderId = batch?.leaderId;
    final leader = leaderId == null ? null : ref.watch(userByIdProvider(leaderId));
    final onlyCaller = standing.isCaller && !standing.canMove;
    final contact = caller?.emergency;
    final rows = <Widget>[
      if (closed == null && !onlyCaller)
        for (final entry in about) _AboutRow(entry, batchId: batchId!),
      // A number shared for the days on the trail closes again with the rest.
      if (!standing.isCaller &&
          (closed == null || incident.isOpen || !standing.isLeader) &&
          caller != null &&
          caller.phone.isNotEmpty) ...[
        if (!about.any((entry) => entry.participant.phone == caller.phone))
          _call(
            caller.name,
            '${_role(caller, batch)}, who ${incident.kind == IncidentKind.sos ? 'called' : 'raised it'}',
            caller.phone,
          ),
        if (incident.isOpen &&
            about.isEmpty &&
            caller.id != leaderId &&
            contact != null &&
            contact.phone.isNotEmpty)
          _call(contact.name, '${contact.relation} of ${caller.firstName}'.trim(), contact.phone),
      ],
      if (leader != null && leader.id != me && leader.id != incident.reporterId)
        _call(leader.name, 'Leads the batch', leader.phone),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(onlyCaller ? 'Who knows' : 'People'),
        RowGroup(children: rows),
      ],
    );
  }

  static String _role(AppUser user, Batch? batch) =>
      batch?.leaderId == user.id ? 'Leads the batch' : user.role.label;

  static Widget _call(String name, String who, String number) => CallRow(
    name: name,
    about: '$who, $number${isSampleNumber(number) ? '. $sampleNumberNote.' : ''}',
    number: number,
  );
}

/// The person it is about with what a doctor asks first. Opens their card, which
/// has the numbers to call.
class _AboutRow extends ConsumerWidget {
  const _AboutRow(this.entry, {required this.batchId});

  final RosterEntry entry;
  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = entry.participant, last = entry.latest;
    return TrailRow(
      leading: Avatar(initials: initialsOf(person.name), role: Role.member, size: 44),
      title: person.name,
      detail: [
        'Age ${person.age}, blood group ${person.bloodGroup ?? 'not known'}.',
        if (last != null)
          '${last.needsAttention ? flagLine(last) : 'Oxygen ${last.spo2}%, pulse ${last.pulse}'} '
              'at ${Format.time(last.at)}.',
        'Health, and who to call.',
      ].join(' '),
      onTap: () => showPerson(context, batchId, person.id),
    );
  }
}

/// How high, and where the phone said it was. What is not known is called that.
class IncidentPlace extends ConsumerWidget {
  const IncidentPlace(this.incident, {super.key});

  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = incident.trekId == null ? null : ref.watch(trekByIdProvider(incident.trekId!));
    final batch = incident.batchId == null ? null : ref.watch(batchByIdProvider(incident.batchId!));
    final day = batch?.dayNumberOn(incident.createdAt);
    final position = incident.coordinates, height = incident.altitudeM;
    final shown = height == null ? null : ref.altitude(height);
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Where'),
        if (trek != null) ...[
          Text(
            [
              if (day != null) 'Day $day of ${trek.name}' else trek.name,
              '${trek.district} district',
              trek.state,
            ].join(', '),
            style: Type.body.ink(context),
          ),
          const SizedBox(height: 16),
        ],
        Wrap(
          spacing: 28,
          runSpacing: 16,
          children: [
            Figure(value: shown ?? 'Not known', label: 'Height, about', size: 26),
            Figure(value: position ?? 'Not known', label: 'Position', size: 26),
          ],
        ),
        if (incident.positionAt case final at?) ...[
          const SizedBox(height: 10),
          Text(
            'The phone was there ${positionWhen(at, now)}, '
            '${positionWithin(incident.positionWithinM ?? 0)}.',
            style: Type.body.soft(context),
          ),
        ],
        if (position == null) ...[
          const SizedBox(height: 10),
          Text(
            'The phone had no position. Ask for a place name, a stream or a ridge, and write it '
            'down as a note.',
            style: Type.body.soft(context),
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (incident.hasPosition)
              QuietButton(
                label: 'Open in maps',
                icon: Icons.map_outlined,
                onPressed: () => Outside.map(
                  context,
                  incident.lat!,
                  incident.lng!,
                  incident.isDrill ? 'The drill' : 'The incident',
                ),
              ),
            QuietButton(
              label: 'Copy for a message',
              icon: Icons.copy_rounded,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: handOver(incident, trek, shown)));
                showToast(context, 'Copied, ready to paste', icon: Icons.copy_rounded);
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// The incident in a few lines, to paste into a message or read out on 112.
String handOver(Incident incident, Trek? trek, String? height) => [
  if (incident.isDrill) 'DRILL. This is a practice, not an emergency.',
  '${incident.kind.label}, ${incident.severity.label.toLowerCase()}. ${incident.status.stone}.',
  'Raised ${Format.day(incident.createdAt)}, ${Format.time(incident.createdAt)} by '
      '${incident.reporterName}',
  if (trek != null) '${trek.name}, ${trek.district} district, ${trek.state}',
  if (height != null) 'Height about $height',
  [
    'Position ${incident.coordinates ?? 'not known'}',
    if (incident.positionAt case final at?) ...[
      positionWithin(incident.positionWithinM ?? 0),
      // Read later than it is copied, so the hour and not how long ago.
      'at ${Format.time(at)} on ${Format.day(at)}',
    ],
  ].join(', '),
  if (incident.note.isNotEmpty) incident.note,
].join('\n');

/// What the checked safety texts say about this kind of thing. The first part
/// of the first one is open, the rest are a tap away.
class WhatToDo extends StatelessWidget {
  const WhatToDo(this.kind, {required this.isDrill, super.key});

  final IncidentKind kind;
  final bool isDrill;

  @override
  Widget build(BuildContext context) {
    final cards = Protocol.of(kind);
    final first = cards.first.parts.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('What to do'),
        if (isDrill) const DrillBand(nobodyCalls),
        Text(first.title, style: Type.heading.ink(context)),
        const SizedBox(height: 4),
        // What "these" are, before what to do about them.
        if (kind == IncidentKind.altitude) ...[
          for (final sign in [...Safety.brain.signs, ...Safety.lungs.signs]) BulletLine(sign),
          const SizedBox(height: 6),
        ],
        Text(first.text, style: Type.body.ink(context)),
        const SizedBox(height: 8),
        for (final card in cards)
          TrailRow(
            icon: card.icon,
            title: card.title,
            detail: card.gist,
            onTap: () => showProtocol(context, card, isDrill: isDrill),
          ),
      ],
    );
  }
}

/// 112 and the next numbers for the place where it happened.
class IncidentHelplines extends StatelessWidget {
  const IncidentHelplines(this.trek, {super.key});

  final Trek? trek;

  @override
  Widget build(BuildContext context) {
    final trek = this.trek;
    final lines = helplinesFor(helplines, trek?.state ?? '', district: trek?.district).take(4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          trek == null ? 'Helplines' : 'Helplines in ${trek.state}',
          action: 'All helplines',
          onAction: () => context.push(Routes.helplines),
        ),
        RowGroup(
          children: [
            for (final line in lines)
              CallRow(name: line.number, about: line.name, number: line.number),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Numbers checked on ${Format.date(DateTime.parse(helplinesCheckedOn))}',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}
