import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';

import '../domain/sample.dart';
import 'phone.dart';

void main() {
  late Phone phone;
  late ApprovalsNotifier approvals;
  setUp(() {
    phone = Phone();
    approvals = phone.read(approvalsProvider.notifier);
  });

  group('asking for a role', () {
    test('changes it once an admin says yes', () {
      final zara = phone.join('Zara Ansari');
      final request = approvals.applyForRole(
        role: Role.leader,
        note: 'Five seasons in Garhwal.',
        documents: const ['BMC', 'WFR'],
      );
      expect(phone.read(roleProvider), Role.member);
      expect(phone.read(myApprovalsProvider).single.isPending, isTrue);

      phone.as(DemoAccounts.admin);
      expect(phone.read(pendingApprovalsProvider).last.id, request.id);
      expect(phone.read(myNoticesProvider).first.title, 'Zara Ansari wants to be a trek leader');
      approvals.decide(request.id, true);
      expect(phone.read(pendingApprovalsProvider).map((a) => a.id), isNot(contains(request.id)));
      expect(phone.read(auditProvider).first.text, 'Approved Zara Ansari: Trek leader');

      phone.as(zara.id);
      expect(phone.read(roleProvider), Role.leader);
      expect(phone.read(currentUserProvider)!.certifications, ['BMC', 'WFR']);
      expect(phone.read(myNoticesProvider).first.title, 'You are now a trek leader');
      final decided = phone.read(myApprovalsProvider).single;
      expect(decided.decision, Decision.approved);
      expect(decided.decidedById, DemoAccounts.admin);
    });

    test('changes nothing on a no, says why, and can be tried again', () {
      final zara = phone.join('Zara Ansari');
      final request = approvals.applyForRole(role: Role.organiser, company: ' Neem Trails ');
      expect(
        () => approvals.applyForRole(role: Role.organiser, company: 'Neem Trails'),
        refuses(Refusal.clash),
      );

      phone.as(DemoAccounts.admin);
      approvals.decide(request.id, false, 'Please add your registration.');
      expect(
        phone.read(auditProvider).first.text,
        'Turned down Zara Ansari: Organiser. Please add your registration.',
      );
      expect(() => approvals.decide(request.id, true), refuses(Refusal.tooLate));

      phone.as(zara.id);
      expect(phone.read(roleProvider), Role.member);
      expect(phone.read(currentUserProvider)!.company, isNull);
      expect(phone.read(myNoticesProvider).first.body, 'Please add your registration.');
      final again = approvals.applyForRole(role: Role.organiser, company: 'Neem Trails');
      phone.as(DemoAccounts.admin);
      approvals.decide(again.id, true);
      expect(phone.user(zara.id).role, Role.organiser);
      expect(phone.user(zara.id).company, 'Neem Trails');
    });

    test('an old one does not take away what an admin has given since', () {
      final zara = phone.join('Zara Ansari');
      final lead = approvals.applyForRole(role: Role.leader, documents: const ['BMC']);
      final run = approvals.applyForRole(role: Role.organiser, company: 'Neem Trails');
      phone.as(DemoAccounts.admin);
      approvals.decide(run.id, true);
      expect(() => approvals.decide(lead.id, true), refuses(Refusal.tooLate));
      expect(phone.user(zara.id).role, Role.organiser);
      approvals.decide(lead.id, false);
      expect(phone.user(zara.id).role, Role.organiser);

      // The way up stays open: a leader may become an organiser.
      final bikram = phone.join('Bikram Rai', role: Role.leader);
      final next = approvals.applyForRole(role: Role.organiser, company: 'Rai Treks');
      phone.as(DemoAccounts.admin);
      approvals.decide(next.id, true);
      expect(phone.user(bikram.id).role, Role.organiser);
    });

    test('still brings what stands on the paper to somebody who was given the role by hand', () {
      final zara = phone.join('Zara Ansari');
      final run = approvals.applyForRole(role: Role.organiser, company: 'Neem Trails');
      phone.as(DemoAccounts.admin);
      phone.read(usersProvider.notifier).setRole(zara.id, Role.organiser);
      expect(phone.user(zara.id).company, isNull);
      approvals.decide(run.id, true);
      expect(phone.user(zara.id).role, Role.organiser);
      expect(phone.user(zara.id).company, 'Neem Trails');
      expect(phone.read(pendingApprovalsProvider).map((a) => a.id), isNot(contains(run.id)));
    });

    test('is for the two roles one can apply for', () {
      phone.join('Zara Ansari');
      for (final role in [Role.explorer, Role.member, Role.admin]) {
        expect(() => approvals.applyForRole(role: role), refuses(Refusal.invalid));
      }
      expect(() => approvals.applyForRole(role: Role.organiser), refuses(Refusal.invalid));
      phone.join('Bikram Rai', role: Role.leader);
      expect(() => approvals.applyForRole(role: Role.leader), refuses(Refusal.clash));
    });
  });

  group('listing a trek', () {
    final draft = ridge.copyWith(rating: 5, ratingCount: 900, avoidMonths: const []);

    test('keeps it out of sight until it is approved, then it can be sold', () {
      phone.as(DemoAccounts.organiser);
      final trek = approvals.submitTrek(draft, note: 'Ready');
      expect(trek.id, 'test-ridge');
      expect(trek.status, TrekStatus.inReview);
      expect(trek.organiserId, DemoAccounts.organiser);
      expect(trek.ratingCount, 0);
      expect(phone.read(liveTreksProvider).map((t) => t.id), isNot(contains(trek.id)));
      expect(() => phone.openBatch(trek: trek), refuses(Refusal.invalid));

      phone.as(DemoAccounts.admin);
      final request = phone.read(pendingApprovalsProvider).firstWhere((a) => a.trekId == trek.id);
      expect(request.kind, ApprovalKind.trekListing);
      approvals.decide(request.id, true);
      expect(phone.read(liveTreksProvider).map((t) => t.id), contains(trek.id));
      phone.openBatch(trek: trek);
      phone.as(DemoAccounts.member);
      expect(phone.read(openBatchesForProvider(trek.id)), hasLength(1));

      phone.as(DemoAccounts.organiser);
      expect(phone.read(myNoticesProvider).first.title, 'Test Ridge is live');
      expect(() => approvals.submitTrek(trek), refuses(Refusal.tooLate));
    });

    test('a trek that was turned down can be mended and sent in again', () {
      phone.as(DemoAccounts.organiser);
      final trek = approvals.submitTrek(draft);
      phone.as(DemoAccounts.admin);
      approvals.decide(phone.read(pendingApprovalsProvider).last.id, false, 'Add a water source.');
      expect(phone.read(trekByIdProvider(trek.id))!.status, TrekStatus.rejected);

      phone.as(DemoAccounts.organiser);
      final mended = approvals.submitTrek(trek.copyWith(water: 'A spring at the first camp'));
      expect(mended.id, trek.id);
      expect(phone.read(trekByIdProvider(trek.id))!.status, TrekStatus.inReview);
      // Changing it once more while it waits must not queue it twice.
      approvals.submitTrek(mended);
      expect(phone.read(pendingApprovalsProvider).where((a) => a.trekId == trek.id), hasLength(1));
      phone.as(DemoAccounts.admin);
      approvals.decide(phone.read(pendingApprovalsProvider).last.id, true);
      expect(phone.read(trekByIdProvider(trek.id))!.water, 'A spring at the first camp');
      expect(phone.read(trekByIdProvider(trek.id))!.status, TrekStatus.live);
    });

    test('never overwrites a trek of someone else', () {
      phone.as(DemoAccounts.organiser);
      final first = approvals.submitTrek(draft);
      phone.join('Other Organiser', role: Role.organiser);
      final second = approvals.submitTrek(draft.copyWith(id: first.id, tagline: 'Mine'));
      expect(second.id, 'test-ridge-2');
      expect(phone.read(trekByIdProvider(first.id))!.tagline, draft.tagline);

      final shipped = phone.read(liveTreksProvider).first;
      final copy = approvals.submitTrek(shipped.copyWith(tagline: 'Mine'));
      expect(copy.id, isNot(shipped.id));
      expect(phone.read(trekByIdProvider(shipped.id))!.tagline, shipped.tagline);
    });

    test('needs a name, a price, months and a route that runs forward', () {
      phone.as(DemoAccounts.organiser);
      for (final (what, wrong) in [
        ('name', draft.copyWith(name: ' ')),
        ('price', draft.copyWith(priceFromInr: 0)),
        ('months', draft.copyWith(bestMonths: const [])),
        ('days', draft.copyWith(days: 0)),
        ('no route', draft.copyWith(waypoints: const [])),
        ('one point', draft.copyWith(waypoints: [draft.waypoints.first])),
        ('backwards', draft.copyWith(waypoints: draft.waypoints.reversed.toList())),
        ('doubled', draft.copyWith(waypoints: [...draft.waypoints, draft.waypoints.last])),
      ]) {
        expect(() => approvals.submitTrek(wrong), refuses(Refusal.invalid), reason: what);
      }
    });
  });

  test('pausing takes a trek off the list; only its organiser or an admin may', () {
    final treks = phone.read(treksProvider.notifier);
    final trek = phone.listTrek();
    final shipped = phone.read(liveTreksProvider).firstWhere((t) => t.organiserId == null);
    phone.as(DemoAccounts.organiser);
    treks.setPaused(trek.id, true);
    expect(phone.read(liveTreksProvider).map((t) => t.id), isNot(contains(trek.id)));
    expect(() => treks.setPaused(shipped.id, true), refuses(Refusal.notYours));

    phone.as(DemoAccounts.admin);
    treks.setPaused(trek.id, false);
    treks.setPaused(shipped.id, true);
    expect(phone.read(trekByIdProvider(trek.id))!.status, TrekStatus.live);
    expect(phone.read(trekByIdProvider(shipped.id))!.status, TrekStatus.paused);

    // Resuming is no way around approval.
    final waiting = phone.read(treksProvider).firstWhere((t) => t.status == TrekStatus.inReview);
    treks.setPaused(waiting.id, false);
    expect(phone.read(trekByIdProvider(waiting.id))!.status, TrekStatus.inReview);
  });
}
