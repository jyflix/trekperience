import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../live/track_filter.dart' show metresBetween;
import '../seed/seeder.dart';
import 'audit.dart';
import 'batches.dart';
import 'bookings.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'settings.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// Every incident on this phone, newest first. Screens want
/// [visibleIncidentsProvider].
final incidentsProvider = NotifierProvider<IncidentsNotifier, List<Incident>>(
  IncidentsNotifier.new,
);

/// The incidents the signed-in person should know about, open ones first, then
/// by how serious and how recent. Admins see all of them, leaders and
/// organisers the ones on their batches, and everyone the ones they raised.
final visibleIncidentsProvider = Provider<List<Incident>>((ref) {
  final guard = ref.watch(guardProvider);
  final all = ref.watch(incidentsProvider);
  bool visible(Incident incident) {
    if (guard.can(Permission.runSafetyDesk)) return true;
    if (incident.reporterId == (guard.user?.id ?? guestId)) return true;
    final batchId = incident.batchId;
    return batchId != null && ref.watch(runsBatchProvider(batchId));
  }

  return all.where(visible).toList()..sort(_mostUrgentFirst);
});

/// Null when it does not exist or is none of the signed-in person's business.
final incidentByIdProvider = Provider.family<Incident?, String>((ref, id) {
  for (final incident in ref.watch(visibleIncidentsProvider)) {
    if (incident.id == id) return incident;
  }
  return null;
});

/// The SOS the person holding the phone has out, if any.
final mySosProvider = Provider<Incident?>((ref) {
  final me = ref.watch(currentUserProvider)?.id ?? guestId;
  for (final incident in ref.watch(incidentsProvider)) {
    if (incident.isOpen && incident.kind == IncidentKind.sos && incident.reporterId == me) {
      return incident;
    }
  }
  return null;
});

/// What an answer in the app is worth, for whoever called. There is no service
/// behind it, so no answer may sound as if somebody were coming.
String demoAnswer(Incident call) =>
    '${call.status == IncidentStatus.acknowledged ? 'Seen' : 'Answered'} in the app, on this phone. '
    '${call.isDrill ? 'This is a drill.' : 'It is part of the demo. Call 112 if you have not.'}';

/// Stands in for a person when somebody calls for help without signing in.
const guestId = 'guest';

int _mostUrgentFirst(Incident a, Incident b) {
  if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
  if (a.isOpen && a.severity != b.severity) {
    return b.severity.index.compareTo(a.severity.index);
  }
  return b.createdAt.compareTo(a.createdAt);
}

class IncidentsNotifier extends PersistedList<Incident> with SeededState {
  @override
  String storeKey() => 'incidents';

  @override
  List<Incident> pick(SeedWorld world) => world.incidents;

  @override
  Incident readItem(Json json) => Incident.fromJson(json);

  @override
  Json writeItem(Incident item) => item.toJson();

  /// Calls for help. Works for anyone holding the phone: signed out, suspended
  /// or brand new.
  ///
  /// Leave [batchId] out and the batch the person is walking with is filled in,
  /// so its leader hears too. A second SOS while the first is still open adds
  /// to it, newest position included, rather than splitting the rescue in two.
  ///
  /// [aboutIds] are the participants it is about, when that is somebody else on
  /// the batch. [positionAt] is when the phone was at [lat] and [lng], to within
  /// [positionWithinM] metres.
  Incident raise({
    required IncidentKind kind,
    Severity? severity,
    String? trekId,
    String? batchId,
    double? lat,
    double? lng,
    DateTime? positionAt,
    int? positionWithinM,
    int? altitudeM,
    String note = '',
    Iterable<String> aboutIds = const [],
  }) {
    guard.require(Permission.raiseSos);
    final reporter = peek(currentUserProvider);
    final name = reporter?.name ?? 'Someone who is not signed in';

    final open = kind == IncidentKind.sos ? peek(mySosProvider) : null;
    if (open != null) {
      final about = _onBatch(open.batchId, {...open.aboutIds, ...aboutIds});
      final there = lat == null || lng == null
          ? open.copyWith(altitudeM: altitudeM)
          : open.movedTo(
              lat: lat,
              lng: lng,
              at: positionAt,
              withinM: positionWithinM,
              altitudeM: altitudeM,
            );
      final updated = there.copyWith(
        aboutIds: [for (final person in about) person.id],
        aboutNames: [for (final person in about) person.name],
        events: [
          ...open.events,
          _event(['Still needs help.', if (note.trim().isNotEmpty) note.trim()].join(' ')),
        ],
      );
      _put(updated);
      _alert(updated, '$name is still calling for help');
      return updated;
    }

    final batch = batchId != null
        ? peek(batchByIdProvider(batchId))
        : reporter == null
        ? null
        : _walkingWith(reporter.id);
    final about = _onBatch(batch?.id, aboutIds);
    final incident = Incident(
      id: ids.next('in'),
      kind: kind,
      severity: severity ?? _usual(kind),
      reporterId: reporter?.id ?? guestId,
      reporterName: name,
      trekId: trekId ?? batch?.trekId,
      batchId: batch?.id,
      lat: lat,
      lng: lng,
      positionAt: positionAt,
      positionWithinM: positionWithinM,
      altitudeM: altitudeM,
      note: note.trim(),
      aboutIds: [for (final person in about) person.id],
      aboutNames: [for (final person in about) person.name],
      events: [
        _event(
          note.trim().isEmpty ? '${kind.label} raised' : note.trim(),
          status: IncidentStatus.raised,
        ),
      ],
      createdAt: now,
      isDrill: peek(flagsProvider).sosDrill,
    );
    state = [incident, ...state];
    _alert(incident, '${kind.label}: ${incident.who}');
    return incident;
  }

  /// Keeps the position of somebody's own call up to date. Whoever helps hears
  /// of it when there was none before, or when they have moved a long way, and
  /// not at every step.
  void placeMe(
    String id, {
    required double lat,
    required double lng,
    required DateTime at,
    int? withinM,
    int? altitudeM,
  }) {
    final incident = _visible(id);
    if (!incident.isOpen || incident.reporterId != (peek(currentUserProvider)?.id ?? guestId)) {
      return;
    }
    final moved = incident.movedTo(
      lat: lat,
      lng: lng,
      at: at,
      withinM: withinM,
      altitudeM: altitudeM,
    );
    final isFirst = !incident.hasPosition;
    final metresAway = isFirst ? 0.0 : metresBetween(incident.lat!, incident.lng!, lat, lng);
    if (!isFirst && metresAway < _farMetres) {
      _put(moved);
      return;
    }
    // Within the doubt about the old one it is the same place, better known.
    final isCloser = metresAway <= (incident.positionWithinM ?? 0);
    final within = withinM == null || withinM <= 0 ? '' : ', to within ${metres(withinM)}';
    final updated = moved.copyWith(
      events: [
        ...moved.events,
        _event(
          '${isFirst
              ? 'Position found'
              : isCloser
              ? 'More exact position found'
              : 'Has moved. New position'}$within.',
        ),
      ],
    );
    _put(updated);
    final news = isFirst
        ? 'position found'
        : isCloser
        ? 'more exact position found'
        : 'has moved';
    _alert(updated, '${incident.reporterName}: $news');
  }

  /// Further than this, a rescue would go to the wrong place.
  static const _farMetres = 500;

  /// Moves an incident on. The safety desk may, and the leader of the batch it
  /// happened on. There is no going back: a mistake is corrected with a note.
  void advance(String id, IncidentStatus status, [String text = '']) {
    final incident = _handled(id);
    if (status.index <= incident.status.index) {
      throw StoreRefusal(Refusal.tooLate, 'This is already marked “${incident.status.label}”.');
    }
    final updated = incident.copyWith(
      status: status,
      events: [
        ...incident.events,
        _event(text.trim().isEmpty ? status.label : text.trim(), status: status),
      ],
    );
    _put(updated);
    if (incident.reporterId != me.id) {
      final title = switch (status) {
        IncidentStatus.raised ||
        IncidentStatus.acknowledged => '${me.firstName} has seen your call',
        IncidentStatus.responding => '${me.firstName} has answered your call',
        IncidentStatus.resolved => 'Your call is closed',
      };
      peek(noticesProvider.notifier).send(
        to: incident.reporterId,
        kind: NoticeKind.safety,
        title: incident.isDrill ? 'Drill. $title' : title,
        body: updated.isOpen
            // Nobody is on the way because of this app. Not even a friendly word
            // may leave somebody waiting for them.
            ? [if (text.trim().isNotEmpty) asSentence(text), demoAnswer(updated)].join(' ')
            : text.trim().isNotEmpty
            ? text.trim()
            : 'If you still need help, call 112 or raise a new one.',
        route: Routes.incident(id),
      );
    }
    // Whoever was called to help has to hear that they can stop.
    if (!updated.isOpen) {
      _alert(
        updated,
        'Closed: ${incident.kind.label}, ${incident.who}',
        says: text.trim().isEmpty ? 'Nobody wrote down how it ended.' : text.trim(),
        besides: incident.reporterId,
      );
    }
    peek(auditProvider.notifier)
        .record('Marked ${incident.kind.label}, ${incident.who}, as “${status.label}”');
  }

  /// Adds to the log without moving the incident on. For the person who raised
  /// it and everyone dealing with it.
  void addNote(String id, String text) {
    final incident = _visible(id);
    if (text.trim().isEmpty) {
      throw const StoreRefusal(Refusal.invalid, 'Write something first.');
    }
    _put(incident.copyWith(events: [...incident.events, _event(text.trim())]));
  }

  /// Lets the person who raised it call it off themselves.
  void markSafe(String id) {
    final incident = _visible(id);
    if (incident.reporterId != (peek(currentUserProvider)?.id ?? guestId)) {
      throw const StoreRefusal(
        Refusal.notYours,
        'Only the person who raised this can say they are safe.',
      );
    }
    if (!incident.isOpen) return;
    final updated = incident.copyWith(
      status: IncidentStatus.resolved,
      events: [
        ...incident.events,
        _event('Says they are safe.', status: IncidentStatus.resolved),
      ],
    );
    _put(updated);
    _alert(updated, '${incident.reporterName} is safe');
  }

  // Small jobs

  Incident _visible(String id) =>
      peek(incidentByIdProvider(id)) ??
      (throw const StoreRefusal(Refusal.notFound, 'That incident is gone.'));

  Incident _handled(String id) {
    final isDesk = guard.can(Permission.runSafetyDesk);
    if (!isDesk) guard.require(Permission.handleBatchIncidents);
    final incident = _visible(id);
    final batch = incident.batchId == null ? null : peek(batchByIdProvider(incident.batchId!));
    if (!isDesk && batch?.leaderId != me.id) {
      throw const StoreRefusal(
        Refusal.notYours,
        'The safety desk or the batch leader has to do that.',
      );
    }
    return incident;
  }

  /// Those of [ids] who have a seat on the batch.
  List<Participant> _onBatch(String? batchId, Iterable<String> ids) {
    if (batchId == null || ids.isEmpty) return const [];
    return [
      for (final booking in peek(batchBookingsProvider(batchId)))
        for (final person in booking.people)
          if (ids.contains(person.id)) person,
    ];
  }

  /// The batch someone is on the trail with at this moment.
  Batch? _walkingWith(String userId) {
    for (final batch in peek(batchesProvider)) {
      if (batch.status != BatchStatus.onTrail) continue;
      if (batch.leaderId == userId) return batch;
      final isOnIt = peek(batchBookingsProvider(batch.id))
          .any((booking) => booking.userId == userId && booking.bookerGoes && !booking.isCancelled);
      if (isOnIt) return batch;
    }
    return null;
  }

  static Severity _usual(IncidentKind kind) => switch (kind) {
    IncidentKind.sos => Severity.critical,
    IncidentKind.altitude || IncidentKind.injury || IncidentKind.lost => Severity.high,
    IncidentKind.weather => Severity.medium,
    IncidentKind.other => Severity.low,
  };

  IncidentEvent _event(String text, {IncidentStatus? status}) {
    final by = peek(currentUserProvider);
    return IncidentEvent(
      at: now,
      byName: by?.name ?? 'Not signed in',
      byRole: by?.role ?? Role.explorer,
      text: text,
      status: status,
    );
  }

  void _put(Incident incident) =>
      state = [for (final other in state) other.id == incident.id ? incident : other];

  /// Tells everyone who can do something about it, except whoever did this and
  /// [besides], who has heard already. [says] replaces where it happened.
  void _alert(Incident incident, String title, {String? says, String? besides}) {
    final batch = incident.batchId == null ? null : peek(batchByIdProvider(incident.batchId!));
    final trek = incident.trekId == null ? null : peek(trekByIdProvider(incident.trekId!));
    final actor = peek(currentUserProvider)?.id;
    final heading = incident.isDrill ? 'Drill. $title' : title;
    final body = [
      ?trek?.name,
      if (incident.altitudeM case final altitude?) 'at ${metres(altitude)}',
      if (!incident.hasPosition) 'position unknown',
    ].join(', ');
    final notices = peek(noticesProvider.notifier);
    void tell({String? to, Set<Role>? roles}) => notices.send(
      to: to,
      roles: roles,
      kind: NoticeKind.safety,
      title: heading,
      body: says ?? (body.isEmpty ? 'Open it for details.' : _sentence(body)),
      route: Routes.incident(incident.id),
      // A notice to a role reaches everyone in it. Nobody has to open one about
      // what they did themselves.
      readBy: {?actor},
    );

    tell(roles: const {Role.admin});
    final people = {?batch?.leaderId, ?batch?.organiserId};
    for (final userId in people.difference({actor, besides})) {
      tell(to: userId);
    }
  }
}

String _sentence(String text) => '${text[0].toUpperCase()}${text.substring(1)}.';
