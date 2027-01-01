import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/reviews.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/trail_reports.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';

import '../domain/sample.dart';
import 'phone.dart';

/// Every action in the store that only some roles may do, aimed at things that
/// do not exist: the role has to be checked before anything else.
final _actions = <String, (Set<Role>, void Function(Phone phone))>{
  'save a trek': (
    {...Role.values},
    (phone) => phone.read(savedTreksProvider.notifier).toggle('ridge'),
  ),
  'finish a lesson': (
    {...Role.values},
    (phone) => phone.read(learnProvider.notifier).complete('none', 1),
  ),
  'tick off training': (
    {...Role.values},
    (phone) => phone.read(trainingProvider.notifier).toggle('none'),
  ),
  'book': (
    {Role.member, Role.leader},
    (phone) => phone.read(bookingsProvider.notifier).book(batchId: 'none', people: const []),
  ),
  'write in the journal': (
    {Role.member, Role.leader},
    (phone) => phone.read(journalProvider.notifier).add(trekId: 'none', startedAt: phone.now),
  ),
  'review': (
    {Role.member, Role.leader},
    (phone) => phone.read(reviewsProvider.notifier).add(trekId: 'none', rating: 0, text: ''),
  ),
  'split a bill': (
    {Role.member, Role.leader},
    (phone) => phone
        .read(expensesProvider.notifier)
        .add(groupId: 'none', title: 'Tea', amountInr: 1, paidBy: 'A', among: const ['A']),
  ),
  'post': (
    {Role.member, Role.leader, Role.organiser, Role.admin},
    (phone) => phone.read(postsProvider.notifier).add(text: 'Namaste'),
  ),
  'comment': (
    {Role.member, Role.leader, Role.organiser, Role.admin},
    (phone) => phone.read(postsProvider.notifier).comment('none', 'Namaste'),
  ),
  'join a buddy': (
    {Role.member, Role.leader, Role.organiser, Role.admin},
    (phone) => phone.read(postsProvider.notifier).joinBuddy('none'),
  ),
  'report a trail': (
    {Role.member, Role.leader, Role.organiser},
    (phone) => phone
        .read(trailReportsProvider.notifier)
        .add(trekId: 'none', condition: TrailCondition.clear, text: 'Dry'),
  ),
  'confirm a trail report': (
    {Role.member, Role.leader, Role.organiser},
    (phone) => phone.read(trailReportsProvider.notifier).confirm('none'),
  ),
  'apply for a role': (
    {Role.explorer, Role.member, Role.leader},
    (phone) => phone.read(approvalsProvider.notifier).applyForRole(role: Role.admin),
  ),
  'check someone in': (
    {Role.leader},
    (phone) => phone.read(bookingsProvider.notifier).checkIn('none', 'none'),
  ),
  'undo a check-in': (
    {Role.leader},
    (phone) => phone.read(bookingsProvider.notifier).undoCheckIn('none', 'none'),
  ),
  'scan a pass': (
    {Role.leader},
    (phone) => phone
        .read(bookingsProvider.notifier)
        .checkInByPass(
          BoardingPass(
            code: 'TRK-NONE2',
            batchId: 'none',
            trekId: 'none',
            start: phone.now,
            heads: 1,
            leadName: 'A',
          ),
        ),
  ),
  'log health': (
    {Role.leader},
    (phone) => phone
        .read(healthProvider.notifier)
        .add(batchId: 'none', participantId: 'none', spo2: 95, pulse: 70, altitudeM: 3000),
  ),
  'count heads': (
    {Role.leader},
    (phone) => phone.read(headcountsProvider.notifier).record(batchId: 'none', here: const {}),
  ),
  'pin in a room': (
    {Role.leader, Role.organiser},
    (phone) => phone.read(roomProvider('none').notifier).pin('none'),
  ),
  'start a batch': (
    {Role.leader, Role.organiser},
    (phone) => phone.read(batchesProvider.notifier).setStatus('none', BatchStatus.onTrail),
  ),
  'move an incident on': (
    {Role.leader, Role.admin},
    (phone) => phone.read(incidentsProvider.notifier).advance('none', IncidentStatus.resolved),
  ),
  'open a batch': (
    {Role.organiser},
    (phone) => phone
        .read(batchesProvider.notifier)
        .create(trekId: 'none', start: phone.now, capacity: 1, priceInr: 1, meetingPoint: 'Gate'),
  ),
  'change a batch': (
    {Role.organiser},
    (phone) => phone.read(batchesProvider.notifier).update('none', priceInr: 1),
  ),
  // An admin only while its organiser cannot.
  'cancel a batch': (
    {Role.organiser, Role.admin},
    (phone) => phone.read(batchesProvider.notifier).cancel('none'),
  ),
  'assign a leader': (
    {Role.organiser},
    (phone) => phone.read(batchesProvider.notifier).assignLeader('none', null),
  ),
  'list a trek': (
    {Role.organiser},
    (phone) => phone.read(approvalsProvider.notifier).submitTrek(ridge.copyWith(name: '')),
  ),
  'pause a trek': (
    {Role.organiser, Role.admin},
    (phone) =>
        phone.read(treksProvider.notifier).setPaused(phone.read(treksProvider).first.id, true),
  ),
  'decide an approval': (
    {Role.admin},
    (phone) => phone.read(approvalsProvider.notifier).decide('none', true),
  ),
  'change a role': (
    {Role.admin},
    (phone) => phone.read(usersProvider.notifier).setRole('none', Role.admin),
  ),
  'suspend someone': (
    {Role.admin},
    (phone) => phone.read(usersProvider.notifier).setSuspended('none', true),
  ),
  'take a post down': ({Role.admin}, (phone) => phone.read(postsProvider.notifier).hide('none')),
  'put a post back': ({Role.admin}, (phone) => phone.read(postsProvider.notifier).restore('none')),
  'publish a banner': (
    {Role.admin},
    (phone) => phone
        .read(announcementsProvider.notifier)
        .publish(level: AdvisoryLevel.info, title: 'Hi', body: ''),
  ),
  'withdraw a banner': (
    {Role.admin},
    (phone) => phone.read(announcementsProvider.notifier).withdraw('none'),
  ),
  'flip a switch': (
    {Role.admin},
    (phone) => phone.read(flagsProvider.notifier).set(const AppFlags(bookingOpen: false)),
  ),
};

/// Actions open to any account, which a suspended one still may not do.
final _everyday = <String, void Function(Phone phone)>{
  'edit a profile': (phone) =>
      phone.read(usersProvider.notifier).updateMe((me) => me.copyWith(city: 'Pune')),
  'finish Trail-ready': (phone) => phone.read(usersProvider.notifier).promoteIfTrailReady(),
  'say shabash': (phone) => phone.read(postsProvider.notifier).toggleShabash('none'),
  'report a post': (phone) => phone.read(postsProvider.notifier).report('none', ''),
  'delete a post': (phone) => phone.read(postsProvider.notifier).remove('none'),
  'write in a room': (phone) => phone.read(roomProvider('none').notifier).send('Hi'),
  'edit the journal': (phone) => phone.read(journalProvider.notifier).remove('none'),
};

/// What the store threw, or null when it went through.
Object? _outcome(void Function() action) {
  try {
    action();
    return null;
  } on Exception catch (problem) {
    return problem;
  }
}

void main() {
  group('the store asks the role itself:', () {
    for (final MapEntry(key: what, value: (allowed, action)) in _actions.entries) {
      test(
        '$what: ${allowed.length == Role.values.length ? 'anyone' : allowed.map((r) => r.name).join(', ')}',
        () {
          for (final id in DemoAccounts.all) {
            final phone = Phone()..as(id);
            final outcome = _outcome(() => action(phone));
            expect(
              outcome,
              allowed.contains(phone.read(roleProvider))
                  ? isNot(isA<PermissionDenied>())
                  : isA<PermissionDenied>(),
              reason: id,
            );
          }
        },
      );
    }
  });

  test('someone signed out can look, learn and pack, but not act', () {
    final phone = Phone();
    for (final MapEntry(key: what, value: (allowed, action)) in _actions.entries) {
      if (allowed.contains(Role.explorer)) continue;
      expect(_outcome(() => action(phone)), isA<PermissionDenied>(), reason: what);
    }
    for (final MapEntry(key: what, value: action) in _everyday.entries) {
      expect(() => action(phone), refuses(Refusal.signedOut), reason: what);
    }
    phone.read(savedTreksProvider.notifier).toggle('ridge');
    expect(phone.read(savedTreksProvider), {'ridge'});
    phone.read(packingProvider('ridge').notifier).toggle('boots');
    expect(phone.read(packingProvider('ridge')).packed, {'boots'});
  });

  test('a suspended account can only call for help, until it is let back in', () {
    final phone = Phone()..as(DemoAccounts.admin);
    phone.read(usersProvider.notifier).setSuspended(DemoAccounts.leader, true);
    phone.as(DemoAccounts.leader);

    for (final MapEntry(key: what, value: (_, action)) in _actions.entries) {
      expect(() => action(phone), refuses(Refusal.suspended), reason: what);
    }
    for (final MapEntry(key: what, value: action) in _everyday.entries) {
      expect(() => action(phone), refuses(Refusal.suspended), reason: what);
    }
    expect(phone.read(incidentsProvider.notifier).raise(kind: IncidentKind.sos).isOpen, isTrue);
    expect(phone.read(myNoticesProvider).map((n) => n.title), contains('Your account is paused'));
    phone.read(noticesProvider.notifier).markAllRead();
    expect(phone.read(unreadCountProvider), 0);
    // Nor is anybody kept from giving up what they have paid for.
    expect(() => phone.read(bookingsProvider.notifier).cancel('none'), refuses(Refusal.notFound));

    phone.as(DemoAccounts.admin);
    phone.read(usersProvider.notifier).setSuspended(DemoAccounts.leader, false);
    phone.as(DemoAccounts.leader);
    expect(phone.read(postsProvider.notifier).add(text: 'Back').authorId, DemoAccounts.leader);
  });
}
