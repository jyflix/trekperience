import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/users.dart';

import 'phone.dart';

void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  group('signing in', () {
    test('starts signed out, as an explorer', () {
      expect(phone.read(sessionProvider).isSignedIn, isFalse);
      expect(phone.read(currentUserProvider), isNull);
      expect(phone.read(roleProvider), Role.explorer);
    });

    test('has every demo account in its role', () {
      const roles = {
        DemoAccounts.explorer: Role.explorer,
        DemoAccounts.member: Role.member,
        DemoAccounts.leader: Role.leader,
        DemoAccounts.organiser: Role.organiser,
        DemoAccounts.admin: Role.admin,
      };
      for (final MapEntry(key: id, value: role) in roles.entries) {
        phone.as(id);
        expect(phone.read(roleProvider), role);
      }
    });

    test('a new number becomes an explorer with a welcome, the same number finds them', () {
      final session = phone.read(sessionProvider.notifier);
      final user = session.signInWithPhone('098765 43210', ' Zara Ansari ', 'Nagpur ');
      expect(user.name, 'Zara Ansari');
      expect(user.phone, '+91 98765 43210');
      expect(user.city, 'Nagpur');
      expect(user.role, Role.explorer);
      expect(phone.read(currentUserProvider)!.id, user.id);
      expect(phone.read(unreadCountProvider), 1);

      session.signOut();
      expect(phone.read(currentUserProvider), isNull);
      expect(session.signInWithPhone('+91 98765-43210', 'Someone').id, user.id);
      expect(phone.read(currentUserProvider)!.name, 'Zara Ansari');
    });

    test('refuses what cannot be an Indian mobile number', () {
      for (final typed in ['', '12345', '1234567890', '+1 415 555 0100', '98765 4321x']) {
        expect(
          () => phone.read(sessionProvider.notifier).signInWithPhone(typed),
          refuses(Refusal.invalid),
          reason: typed,
        );
      }
      expect(() => phone.as('u-nobody'), refuses(Refusal.notFound));
    });

    test('closed sign-ups keep new people out and let old ones in', () {
      phone.as(DemoAccounts.admin);
      final flags = phone.read(flagsProvider);
      phone.read(flagsProvider.notifier).set(flags.copyWith(newSignups: false));
      final session = phone.read(sessionProvider.notifier);
      expect(() => session.signInWithPhone('98765 43210', 'Zara'), refuses(Refusal.switchedOff));

      phone.read(flagsProvider.notifier).set(flags);
      final zara = session.signInWithPhone('98765 43210', 'Zara');
      phone.as(DemoAccounts.admin);
      phone.read(flagsProvider.notifier).set(flags.copyWith(newSignups: false));
      expect(session.signInWithPhone('98765 43210').id, zara.id);
    });

    test('remembers the welcome was watched after signing out', () {
      phone.read(sessionProvider.notifier).finishWelcome();
      phone.as(DemoAccounts.member);
      phone.as(null);
      expect(phone.read(sessionProvider).sawWelcome, isTrue);
    });
  });

  group('becoming a member', () {
    void fillIn() => phone
        .read(usersProvider.notifier)
        .updateMe(
          (me) => me.copyWith(
            phone: '+91 98765 43210',
            emergency: const EmergencyContact(name: 'Asha', phone: '+91 98765 43211'),
            healthDeclared: true,
            idProof: 'Aadhaar',
            promisedOn: DateTime(2026, 5, 15),
          ),
        );

    test('takes all four steps, then happens once', () {
      phone.as(DemoAccounts.explorer);
      final users = phone.read(usersProvider.notifier);
      expect(users.promoteIfTrailReady(), isFalse);
      expect(phone.read(roleProvider), Role.explorer);

      fillIn();
      final xp = phone.read(currentUserProvider)!.xp;
      expect(users.promoteIfTrailReady(), isTrue);
      expect(phone.read(roleProvider), Role.member);
      expect(phone.read(currentUserProvider)!.xp, xp + Xp.trailReady);
      expect(phone.read(myNoticesProvider).first.kind, NoticeKind.role);
      expect(users.promoteIfTrailReady(), isFalse);
      expect(phone.read(currentUserProvider)!.xp, xp + Xp.trailReady);
    });

    test('editing a profile cannot hand out roles, XP or certificates', () {
      phone.as(DemoAccounts.explorer);
      final before = phone.read(currentUserProvider)!;
      phone
          .read(usersProvider.notifier)
          .updateMe(
            (me) => me.copyWith(
              role: Role.admin,
              xp: 9999,
              certifications: const ['WFR'],
              city: 'Mysuru',
            ),
          );
      final after = phone.read(currentUserProvider)!;
      expect(after.city, 'Mysuru');
      expect(after.role, before.role);
      expect(after.xp, before.xp);
      expect(after.certifications, before.certifications);
    });
  });

  group('the admin', () {
    test('changes a role; the person is told and it is written down', () {
      phone.as(DemoAccounts.admin);
      phone.read(usersProvider.notifier).setRole(DemoAccounts.member, Role.leader);
      expect(phone.user(DemoAccounts.member).role, Role.leader);
      expect(phone.read(auditProvider).first.text, contains('Ananya'));
      expect(phone.read(auditProvider).first.actorId, DemoAccounts.admin);

      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider).first.title, 'You are now a trek leader');
    });

    test('suspends someone with a reason they can read', () {
      phone.as(DemoAccounts.admin);
      phone
          .read(usersProvider.notifier)
          .setSuspended(DemoAccounts.member, true, reason: ' Sold seats privately ');
      expect(phone.read(auditProvider).first.text, endsWith(': Sold seats privately'));
      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider).first.body, contains('Sold seats privately\n'));
    });

    test('cannot lock themselves out', () {
      phone.as(DemoAccounts.admin);
      final users = phone.read(usersProvider.notifier);
      expect(() => users.setRole(DemoAccounts.admin, Role.member), refuses(Refusal.invalid));
      expect(() => users.setSuspended(DemoAccounts.admin, true), refuses(Refusal.invalid));
      expect(() => users.setRole('u-nobody', Role.member), refuses(Refusal.notFound));
    });
  });
}
