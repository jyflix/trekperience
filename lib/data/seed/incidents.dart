import 'dart:math';

import '../../domain/domain.dart';
import 'batches.dart';
import 'health.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';

/// On the batch that is out today. Stanzin raised it.
const batchIncidentId = 'in-batch';

/// Somebody on their own, not yet seen by anyone.
const sosIncidentId = 'in-sos';

/// Two that are open and three that ended well. Newest first. [treks] are the
/// ones people can go on.
List<Incident> seedIncidents(
  Moments when,
  SeedBatches batches,
  TrailHealth health,
  List<Booking> bookings,
  List<Trek> treks,
  List<AppUser> users,
) {
  final pen = _Pen({for (final user in users) user.id: user});
  final trail = treks.firstWhere((trek) => trek.id == batches.onTrail.trekId);
  final others = treks.where((trek) => trek.id != trail.id && trek.isBeingWalked);
  final elsewhere = [
    ...others.where((trek) => trek.isInSeason(when.now.month)),
    ...others,
    trail,
  ].first;
  return [
    _sos(when, pen, elsewhere),
    _unwell(pen, health, batches.onTrail, trail, health.patients(bookings)),
    for (final (index, story) in _stories.indexed) _past(when, pen, story, batches, treks, index),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

Incident _sos(Moments when, _Pen pen, Trek trek) {
  final at = when.ago(minutes: 26);
  return pen.incident(
    id: sosIncidentId,
    kind: IncidentKind.sos,
    severity: Severity.critical,
    by: Cast.yash,
    trek: trek,
    share: .6,
    events: [
      pen.event(
        at,
        Cast.yash,
        'Lost my friends when the fog came in. I am standing next to a stream. '
        'Phone is at 30%.',
        IncidentStatus.raised,
      ),
    ],
  );
}

Incident _unwell(_Pen pen, TrailHealth health, Batch batch, Trek trek, List<Participant> about) {
  return pen.incident(
    id: batchIncidentId,
    kind: health.isAltitude ? IncidentKind.altitude : IncidentKind.other,
    severity: health.isAltitude ? Severity.high : Severity.medium,
    by: DemoAccounts.leader,
    trek: trek,
    batch: batch,
    about: about,
    share: .3,
    events: [
      pen.event(
        health.soonAfter(0),
        DemoAccounts.leader,
        health.isAltitude
            ? 'Harpreet has a headache and feels sick. Awake, talking and '
                  'walking straight. Not going any higher today.'
            : 'Harpreet has had a bad stomach since last night and is not '
                  'drinking enough. Awake and talking, resting now.',
        IncidentStatus.raised,
      ),
      pen.event(
        health.soonAfter(7),
        DemoAccounts.admin,
        'Got it. Calling the doctor on duty.',
        IncidentStatus.acknowledged,
      ),
      pen.event(
        health.soonAfter(24),
        DemoAccounts.leader,
        'Drank half a litre and kept it down. Checking again every hour.',
      ),
    ],
  );
}

typedef _Story = ({
  IncidentKind kind,
  Severity severity,
  double share,
  List<(int minutes, String? by, String text, IncidentStatus? status)> events,
});

/// Nobody in the second column means the leader of the batch it happened on.
const List<_Story> _stories = [
  (
    kind: IncidentKind.weather,
    severity: Severity.medium,
    share: .8,
    events: [
      (
        0,
        null,
        'Hail and lightning below {high}. The group has turned around and we '
            'are all going back to {camp}.',
        IncidentStatus.raised,
      ),
      (
        9,
        DemoAccounts.admin,
        'Seen. The storm is moving east and should clear by four.',
        IncidentStatus.acknowledged,
      ),
      (75, null, 'Everyone in camp, counted twice. Tea is on.', IncidentStatus.resolved),
    ],
  ),
  (
    kind: IncidentKind.lost,
    severity: Severity.high,
    share: .4,
    events: [
      (
        0,
        null,
        'One trekker took the wrong fork below {camp}. Last seen twenty minutes '
            'ago. Two of us are going back down.',
        IncidentStatus.raised,
      ),
      (4, DemoAccounts.admin, 'Seen. Calling the forest post.', IncidentStatus.acknowledged),
      (11, DemoAccounts.admin, 'A guard is walking up from {base}.', IncidentStatus.responding),
      (42, null, 'Found at the stream, cold and embarrassed but fine.', IncidentStatus.resolved),
    ],
  ),
  (
    kind: IncidentKind.injury,
    severity: Severity.medium,
    share: .9,
    events: [
      (
        0,
        null,
        'Twisted ankle coming down from {high}. Swollen, but no break as far as '
            'I can tell. The splint is on.',
        IncidentStatus.raised,
      ),
      (
        12,
        DemoAccounts.admin,
        'Help is leaving {base} now. The clinic knows.',
        IncidentStatus.responding,
      ),
      (
        230,
        null,
        'At the clinic. A sprain, two weeks off. Back with family.',
        IncidentStatus.resolved,
      ),
    ],
  ),
];

/// Spreads the stories over the batches that came home. Early in a short season
/// there may be none, and then it happened to a group from outside the app.
Incident _past(
  Moments when,
  _Pen pen,
  _Story story,
  SeedBatches batches,
  List<Trek> treks,
  int index,
) {
  final byId = {for (final trek in treks) trek.id: trek};
  final led = [
    for (final batch in batches.past)
      if (byId[batch.trekId] case final trek?)
        if (batch.leaderId != null && trek.days >= 2 && trek.suits('{high}')) batch,
  ]..sort((a, b) => b.start.compareTo(a.start));
  final batch = led.isEmpty ? null : led[min(3 * index, led.length - 1)];
  final trek = batch == null ? treks[index % treks.length] : byId[batch.trekId]!;
  final day = batch == null
      ? when.today.plusDays(-(16 + 17 * index))
      : batch.start.plusDays(batch.days ~/ 2);
  final noon = DateTime(day.year, day.month, day.day, 12, 10 + 15 * index);
  final leaderId = batch?.leaderId ?? Cast.bikram;
  return pen.incident(
    id: 'in-${story.kind.name}',
    kind: story.kind,
    severity: story.severity,
    by: leaderId,
    trek: trek,
    batch: batch,
    share: story.share,
    events: [
      for (final (minutes, by, text, status) in story.events)
        pen.event(noon.add(Duration(minutes: minutes)), by ?? leaderId, trek.fill(text), status),
    ],
  );
}

/// Writes in the names of the people who would have.
class _Pen {
  const _Pen(this._users);

  final Map<String, AppUser> _users;

  IncidentEvent event(DateTime at, String userId, String text, [IncidentStatus? status]) =>
      IncidentEvent(
        at: at,
        byName: _users[userId]!.name,
        byRole: _users[userId]!.role,
        text: text,
        status: status,
      );

  /// The first event is the call itself; the last one with a status says where
  /// things stand. [share] is how far towards the high point it happened.
  Incident incident({
    required String id,
    required IncidentKind kind,
    required Severity severity,
    required String by,
    required Trek trek,
    Batch? batch,
    List<Participant> about = const [],
    required double share,
    required List<IncidentEvent> events,
  }) {
    final base = trek.base, high = trek.high;
    double between(num from, num to) => from + (to - from) * share;
    return Incident(
      id: id,
      kind: kind,
      severity: severity,
      reporterId: by,
      reporterName: _users[by]!.name,
      trekId: trek.id,
      batchId: batch?.id,
      lat: between(base.lat, high.lat),
      lng: between(base.lng, high.lng),
      altitudeM: between(base.altitudeM, high.altitudeM).round(),
      note: events.first.text,
      aboutIds: [for (final person in about) person.id],
      aboutNames: [for (final person in about) person.name],
      status: events.map((event) => event.status).nonNulls.last,
      events: events,
      createdAt: events.first.at,
    );
  }
}
