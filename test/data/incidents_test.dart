import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/settings.dart';

import '../support/reading.dart';
import 'phone.dart';

void main() {
  late Phone phone;
  late IncidentsNotifier incidents;
  setUp(() {
    phone = Phone();
    incidents = phone.read(incidentsProvider.notifier);
  });

  Incident now(Incident incident) =>
      phone.read(incidentsProvider).firstWhere((other) => other.id == incident.id);
  bool sees(String? id, Incident incident) {
    phone.as(id);
    return phone.read(visibleIncidentsProvider).any((other) => other.id == incident.id);
  }

  /// A batch on the trail today with Zara on it.
  (AppUser leader, AppUser member, Batch batch) walking() {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
    final member = phone.join('Zara Ansari');
    phone.book(batch);
    phone.now = phone.now.plusDays(1);
    phone.as(leader.id);
    phone.read(batchesProvider.notifier).setStatus(batch.id, BatchStatus.onTrail);
    phone.as(member.id);
    return (leader, member, batch);
  }

  test('says who it is about, as long as they are on the batch', () {
    final (leader, _, batch) = walking();
    final zara = phone.read(bookingsProvider).firstWhere((b) => b.batchId == batch.id).people.first;
    phone.as(leader.id);
    final injury = incidents.raise(
      kind: IncidentKind.injury,
      batchId: batch.id,
      note: 'Ankle.',
      aboutIds: [zara.id, 'p-somebody-else'],
    );
    expect(injury.aboutIds, [zara.id]);
    expect(Incident.fromJson(injury.toJson()).aboutIds, [zara.id]);
    expect(Incident.fromJson(injury.toJson()..remove('aboutIds')).aboutIds, isEmpty);
  });

  test('everyone hears the name of who needs help, not of who raised it', () {
    final (leader, _, batch) = walking();
    final zara = phone.read(bookingsProvider).firstWhere((b) => b.batchId == batch.id).people.first;
    phone.as(leader.id);
    final injury = incidents.raise(
      kind: IncidentKind.injury,
      batchId: batch.id,
      note: 'Ankle.',
      aboutIds: [zara.id],
    );
    expect(injury.who, 'Zara Ansari');
    expect(injury.isAboutOthers, isTrue);
    expect(Incident.fromJson(injury.toJson()).who, 'Zara Ansari');
    phone.as(DemoAccounts.admin);
    expect(phone.read(myNoticesProvider).first.title, 'Injury: Zara Ansari');
    incidents.advance(injury.id, IncidentStatus.acknowledged);
    expect(phone.read(auditProvider).first.text, 'Marked Injury, Zara Ansari, as “Seen”');
  });

  test('a longer list is counted, and without one it is whoever raised it', () {
    Incident about(List<String> names) => Incident(
      id: 'i',
      kind: IncidentKind.lost,
      severity: Severity.high,
      reporterId: 'l',
      reporterName: 'Bikram Rai',
      aboutNames: names,
      createdAt: DateTime(2027),
    );
    expect(about(const []).who, 'Bikram Rai');
    expect(about(const []).isAboutOthers, isFalse);
    expect(about(const ['Zara', 'Karthik']).who, 'Zara and Karthik');
    expect(about(const ['Zara', 'Karthik', 'Anil']).who, 'Zara and 2 others');
  });

  test('an SOS from the trail reaches the leader, the organiser and the safety desk', () {
    final (leader, member, batch) = walking();
    final sos = incidents.raise(kind: IncidentKind.sos, lat: 31.1, lng: 78.1, altitudeM: 3100);
    expect(sos.batchId, batch.id);
    expect(sos.trekId, batch.trekId);
    expect(sos.severity, Severity.critical);
    expect(sos.events.single.status, IncidentStatus.raised);
    expect(phone.read(mySosProvider)!.id, sos.id);

    for (final id in [leader.id, member.id, DemoAccounts.organiser, DemoAccounts.admin]) {
      expect(sees(id, sos), isTrue, reason: id);
    }
    for (final id in [DemoAccounts.member, DemoAccounts.leader, DemoAccounts.explorer, null]) {
      expect(sees(id, sos), isFalse, reason: '$id');
      expect(phone.read(incidentByIdProvider(sos.id)), isNull);
    }
    for (final id in [leader.id, DemoAccounts.organiser, DemoAccounts.admin]) {
      phone.as(id);
      final notice = phone.read(myNoticesProvider).first;
      expect(notice.title, 'SOS: Zara Ansari', reason: id);
      expect(notice.body, asWritten('Test Ridge, at 3,100 m.'));
    }
  });

  test('whoever booked only for friends is not on the trail with them', () {
    final (leader, _, batch) = walking();
    final booking = phone.read(batchBookingsProvider(batch.id)).single;
    phone.read(bookingsProvider.notifier).state = [
      booking.copyWith(
        people: const [Participant(id: 'p-norbu', name: 'Norbu Dolma', age: 30)],
      ),
    ];
    final sos = incidents.raise(kind: IncidentKind.sos, lat: 18.5, lng: 73.8);
    expect(sos.batchId, isNull);
    expect(sees(leader.id, sos), isFalse);
  });

  test('moves forward only, and the person who called hears about each step', () {
    final (leader, member, _) = walking();
    final sos = incidents.raise(kind: IncidentKind.sos);

    expect(() => incidents.advance(sos.id, IncidentStatus.resolved), isDenied);
    phone.join('Other Leader', role: Role.leader);
    expect(() => incidents.advance(sos.id, IncidentStatus.acknowledged), refuses(Refusal.notFound));

    phone.as(leader.id);
    incidents.advance(sos.id, IncidentStatus.acknowledged);
    phone.as(DemoAccounts.admin);
    incidents.advance(sos.id, IncidentStatus.responding, 'Team of four left Sankri.');
    expect(phone.read(auditProvider).first.text, contains('SOS, Zara Ansari'));
    expect(() => incidents.advance(sos.id, IncidentStatus.acknowledged), refuses(Refusal.tooLate));

    phone.as(member.id);
    final notices = phone.read(myNoticesProvider).take(2).toList();
    expect(notices.first.title, 'Kabir has answered your call');
    expect(
      notices.first.body,
      'Team of four left Sankri. Answered in the app, on this phone. It is part of the demo. '
      'Call 112 if you have not.',
      reason: 'nobody may wait for a rescue that does not exist',
    );
    expect(notices.last.title, 'Bikram has seen your call');
    incidents.addNote(sos.id, 'We are at the cairn.');

    phone.as(leader.id);
    incidents.advance(sos.id, IncidentStatus.resolved);
    expect(now(sos).events.map((event) => event.status), [
      IncidentStatus.raised,
      IncidentStatus.acknowledged,
      IncidentStatus.responding,
      null,
      IncidentStatus.resolved,
    ]);
    expect(now(sos).isOpen, isFalse);
    phone.as(member.id);
    expect(phone.read(mySosProvider), isNull);
  });

  test('whoever was called to help hears that it is over, and how it ended', () {
    final (leader, member, _) = walking();
    final sos = incidents.raise(kind: IncidentKind.sos);
    List<Notice> heard(String id) {
      phone.as(id);
      return [
        for (final notice in phone.read(myNoticesProvider))
          if (notice.title.contains('Closed:') || notice.title.contains('is closed')) notice,
      ];
    }

    phone.as(leader.id);
    incidents.advance(sos.id, IncidentStatus.resolved, 'Found at the stream.');
    for (final id in [DemoAccounts.organiser, DemoAccounts.admin]) {
      expect(heard(id).single.title, 'Closed: SOS, Zara Ansari');
      expect(heard(id).single.body, 'Found at the stream.');
      expect(phone.read(unreadCountProvider), greaterThan(0));
    }
    expect(heard(member.id).single.title, 'Your call is closed', reason: 'once, not twice');
    expect(heard(leader.id), isEmpty, reason: 'they did it themselves');

    // Without a word nobody is sent to look for what happens next.
    phone.as(member.id);
    final again = incidents.raise(kind: IncidentKind.injury);
    phone.as(DemoAccounts.admin);
    incidents.advance(again.id, IncidentStatus.resolved);
    expect(heard(DemoAccounts.admin).first.isReadBy(DemoAccounts.admin), isTrue);
    expect(heard(member.id).first.body, contains('call 112 or raise a new one'));
    expect(heard(leader.id).single.body, 'Nobody wrote down how it ended.');
  });

  test('calling again adds to the same SOS with the newest position', () {
    final (leader, _, _) = walking();
    final first = incidents.raise(kind: IncidentKind.sos);
    final again = incidents.raise(kind: IncidentKind.sos, lat: 31, lng: 78, note: 'Ankle');
    expect(again.id, first.id);
    expect(now(first).hasPosition, isTrue);
    expect(now(first).events, hasLength(2));
    phone.as(leader.id);
    expect(phone.read(myNoticesProvider).first.title, 'Zara Ansari is still calling for help');

    phone.as(DemoAccounts.admin);
    incidents.advance(first.id, IncidentStatus.resolved);
    phone.as(first.reporterId);
    expect(incidents.raise(kind: IncidentKind.sos).id, isNot(first.id));
  });

  test('keeps the newest position, and only says so when it matters', () {
    final (leader, member, _) = walking();
    final sos = incidents.raise(kind: IncidentKind.sos, altitudeM: 3100);
    final at = phone.now;
    void place(double lat, {int? altitudeM}) => incidents.placeMe(
      sos.id,
      lat: lat,
      lng: 79.58,
      at: phone.now,
      withinM: 12,
      altitudeM: altitudeM,
    );
    place(30.05, altitudeM: 3150);
    expect(now(sos).events.last.text, asWritten('Position found, to within 12 m.'));
    expect(now(sos).positionAt, at);
    expect(now(sos).altitudeM, 3150);

    phone.now = at.add(const Duration(minutes: 20));
    place(30.051);
    expect(now(sos).events, hasLength(2), reason: 'a hundred metres are no news');
    expect(now(sos).lat, 30.051);
    expect(now(sos).positionAt, phone.now);
    expect(now(sos).altitudeM, isNull, reason: 'the height was of the other place');
    place(30.07);
    expect(now(sos).events.last.text, startsWith('Has moved.'));

    final saved = Incident.fromJson(now(sos).toJson());
    expect(saved.positionAt, phone.now);
    expect(saved.positionWithinM, 12);
    phone.as(leader.id);
    expect(phone.read(myNoticesProvider).first.title, 'Zara Ansari: has moved');
    place(31);
    expect(now(sos).lat, 30.07, reason: 'nobody else moves ${member.firstName}');
  });

  test('a rough position that becomes an exact one has not moved', () {
    final (leader, _, _) = walking();
    final sos = incidents.raise(
      kind: IncidentKind.sos,
      lat: 30.05,
      lng: 79.58,
      positionAt: phone.now,
      positionWithinM: 2000,
    );
    void place(double lat) =>
        incidents.placeMe(sos.id, lat: lat, lng: 79.58, at: phone.now, withinM: 12);
    place(30.06);
    expect(now(sos).events.last.text, asWritten('More exact position found, to within 12 m.'));
    final member = now(sos).reporterId;
    phone.as(leader.id);
    expect(phone.read(myNoticesProvider).first.title, endsWith(': more exact position found'));
    phone.as(member);
    place(30.07);
    expect(now(sos).events.last.text, startsWith('Has moved.'));
  });

  test('works without signing in, and calling it off is theirs alone', () {
    final sos = incidents.raise(kind: IncidentKind.sos, note: 'Lost the path');
    expect(sos.reporterId, guestId);
    expect(phone.read(mySosProvider)!.id, sos.id);
    expect(sees(DemoAccounts.admin, sos), isTrue);
    expect(() => incidents.markSafe(sos.id), refuses(Refusal.notYours));

    phone.as(null);
    incidents.markSafe(sos.id);
    expect(now(sos).status, IncidentStatus.resolved);
    expect(phone.read(mySosProvider), isNull);
    phone.as(DemoAccounts.admin);
    expect(phone.read(myNoticesProvider).first.title, endsWith('is safe'));
  });

  test('a leader handles what happens on their batch, not what an organiser can only watch', () {
    final (_, _, batch) = walking();
    final report = incidents.raise(kind: IncidentKind.injury, note: 'Twisted ankle');
    expect(report.batchId, batch.id);
    expect(report.severity, Severity.high);
    phone.as(DemoAccounts.organiser);
    expect(() => incidents.advance(report.id, IncidentStatus.acknowledged), isDenied);
    incidents.addNote(report.id, 'Jeep is on its way.');
    expect(now(report).events.last.byRole, Role.organiser);
  });

  test('sorts what is open and serious first', () {
    phone.as(DemoAccounts.admin);
    incidents.raise(kind: IncidentKind.other);
    final sos = incidents.raise(kind: IncidentKind.sos);
    final shown = phone.read(visibleIncidentsProvider);
    expect(shown.first.id, sos.id);
    final firstClosed = shown.indexWhere((incident) => !incident.isOpen);
    expect(shown.sublist(firstClosed).every((incident) => !incident.isOpen), isTrue);
  });

  test('is marked as a drill while drills are on', () {
    phone.as(DemoAccounts.admin);
    phone.read(flagsProvider.notifier).set(const AppFlags(sosDrill: true));
    phone.as(DemoAccounts.member);
    final sos = incidents.raise(kind: IncidentKind.sos);
    expect(sos.isDrill, isTrue);
    phone.as(DemoAccounts.admin);
    expect(phone.read(myNoticesProvider).first.title, startsWith('Drill. '));
  });
}
