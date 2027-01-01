import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/guard.dart';
import '../../data/store/incidents.dart';
import '../../data/store/roster.dart';
import '../../domain/domain.dart';

/// What everyone sees on an incident, told the same way as on the page of the
/// person who called and on the safety desk.
extension StatusRoad on IncidentStatus {
  IconData get icon => switch (this) {
    IncidentStatus.raised => Icons.campaign_rounded,
    IncidentStatus.acknowledged => Icons.visibility_rounded,
    IncidentStatus.responding => Icons.directions_walk_rounded,
    IncidentStatus.resolved => Icons.flag_rounded,
  };

  /// Its name on the stone.
  String get stone => this == IncidentStatus.resolved ? 'Closed' : label;
}

extension IncidentReading on Incident {
  /// Nobody has as much as looked at it.
  bool get isWaiting => status == IncidentStatus.raised;

  /// Red and amber for what is real, blue for practice. The safety desk uses the
  /// same.
  Color color(Palette c) => isDrill
      ? c.info
      : switch (severity) {
          Severity.critical || Severity.high => c.danger,
          Severity.medium || Severity.low => c.warn,
        };

  /// The step that brought it to [status], and who took it.
  IncidentEvent? stepTo(IncidentStatus status) =>
      events.where((event) => event.status == status).lastOrNull;

  /// "Seen by Kabir Menon 7 min ago", or what has not happened.
  String standing(DateTime now) {
    final step = stepTo(status);
    if (step == null) return status.stone;
    final when = Format.ago(step.at, now);
    return switch (status) {
      IncidentStatus.raised => 'Nobody has answered yet',
      IncidentStatus.acknowledged => 'Seen by ${step.byName} $when',
      IncidentStatus.responding => 'Help on the way since ${Format.time(step.at)}',
      IncidentStatus.resolved => 'Closed by ${step.byName}',
    };
  }

  /// How long it took from the call to the end. Null while it is open.
  Duration? get lasted => stepTo(IncidentStatus.resolved)?.at.difference(createdAt);

  /// Five decimals are about a metre.
  String? get coordinates =>
      hasPosition ? '${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}' : null;
}

/// What nobody has answered comes first, real calls before drills, and then
/// whoever has waited longest.
int byWaiting(Incident a, Incident b) {
  if (a.isWaiting != b.isWaiting) return a.isWaiting ? -1 : 1;
  if (a.isDrill != b.isDrill) return a.isDrill ? 1 : -1;
  return a.createdAt.compareTo(b.createdAt);
}

/// The people on [roster] an incident is about.
List<RosterEntry> aboutOn(Incident incident, List<RosterEntry> roster) => incident.aboutIds.isEmpty
    ? namedIn(incident, roster)
    : [
        for (final entry in roster)
          if (incident.aboutIds.contains(entry.participant.id)) entry,
      ];

/// The same going by the names in its note, for an incident that does not say
/// who it is about.
///
/// A first name counts when it can only be one person: the wrong blood group is
/// worse than none.
List<RosterEntry> namedIn(Incident incident, List<RosterEntry> roster) {
  bool says(String name) => RegExp('\\b${RegExp.escape(name)}\\b').hasMatch(incident.note);
  final firsts = <String, int>{};
  for (final entry in roster) {
    firsts.update(_first(entry), (count) => count + 1, ifAbsent: () => 1);
  }
  return [
    for (final entry in roster)
      if (says(entry.participant.name) || (firsts[_first(entry)] == 1 && says(_first(entry))))
        entry,
  ];
}

String _first(RosterEntry entry) => entry.participant.name.split(' ').first;

/// Who it is about. On the incidents of a batch the people who run it may see
/// that; for everyone else it is whoever called.
final aboutProvider = Provider.family<List<RosterEntry>, String>((ref, incidentId) {
  final incident = ref.watch(incidentByIdProvider(incidentId));
  final batchId = incident?.batchId;
  return batchId == null ? const [] : aboutOn(incident!, ref.watch(rosterProvider(batchId)));
});

/// What the person holding the phone is to an incident.
typedef Standing = ({bool canMove, bool isCaller, bool isLeader});

final standingProvider = Provider.family<Standing, String>((ref, incidentId) {
  final incident = ref.watch(incidentByIdProvider(incidentId));
  final guard = ref.watch(guardProvider);
  final me = guard.user?.id ?? guestId;
  final batchId = incident?.batchId;
  final batch = batchId == null ? null : ref.watch(batchByIdProvider(batchId));
  final isLeader = guard.can(Permission.handleBatchIncidents) && batch?.leaderId == me;
  return (
    canMove: incident != null && (guard.can(Permission.runSafetyDesk) || isLeader),
    isCaller: incident?.reporterId == me,
    isLeader: isLeader,
  );
});

/// What can be said with one tap about the help that is coming.
const onTheWayWords = [
  'I am coming myself.',
  'Two of us are on the way.',
  '112 has been called.',
  'We are bringing them down.',
];

/// Said of somebody who was lost. Who is back is there at the next count too.
const backWithTheGroup = 'Found, and back with the group.';

/// And about how it ended.
List<String> endingWords(IncidentKind kind) => switch (kind) {
  IncidentKind.lost => const [backWithTheGroup, 'With the police now.'],
  IncidentKind.weather => const ['Everyone is in camp and counted.', 'The weather has passed.'],
  IncidentKind.altitude => const [
    'Went down and feels better.',
    'With a doctor now.',
    'On the way home.',
  ],
  IncidentKind.injury => const ['Walking again.', 'With a doctor now.', 'On the way home.'],
  IncidentKind.sos ||
  IncidentKind.other => const ['Safe, and not alone.', 'With a doctor now.', 'Raised by mistake.'],
};
