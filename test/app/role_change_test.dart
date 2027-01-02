import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/hand.dart';
import '../support/launcher.dart';
import '../support/others.dart';
import '../support/whole_app.dart';

// A new role can come at any moment, while they are at something else. Another
// one means other tabs and other desks.
void main() {
  setUpAll(loadFonts);

  /// Somebody who has asked to lead, and the yes that an admin gives on a phone
  /// of their own.
  Future<(Hand, VoidCallback)> applicant(WidgetTester tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member, overrides: [withOthers]);
    final approvals = hand.read(approvalsProvider.notifier);
    final asked = approvals.applyForRole(
      role: Role.leader,
      note: 'Six winters.',
      documents: ['Basic course'],
    );
    return (
      hand,
      () => asOther(hand.app.container, DemoAccounts.admin, () => approvals.decide(asked.id, true)),
    );
  }

  testWidgets('whoever is calling for help hears of it afterwards', (tester) async {
    final (hand, approve) = await applicant(tester);
    await hand.tap('Trail');
    await hand.tap(RegExp('^SOS'));
    final ring = tester.getCenter(find.bySemanticsLabel(RegExp('^Send an SOS')).first);
    final finger = await tester.startGesture(ring);
    for (var ms = 0; ms < 3900; ms += 100) {
      if (ms == 1500) approve();
      await tester.pump(const Duration(milliseconds: 100));
    }
    await finger.up();
    await letSettle(tester, 4);
    expect(hand.read(mySosProvider), isNotNull, reason: 'They held it for four seconds.');
    expect(hand.app.at, Routes.sos);

    await hand.back();
    await letSettle(tester, 4);
    await hand.sees('Ananya, you are a trek leader now');
    await hand.putDown();
  });

  testWidgets('SOS from the icon goes before the news', (tester) async {
    final launcher = Launcher.install();
    final hand = await Hand.open(tester, as: DemoAccounts.explorer);
    hand.app.container
        .read(usersProvider.notifier)
        .updateMe(
          (me) => me.copyWith(
            phone: '+91 98123 45678',
            emergency: const EmergencyContact(name: 'Leela Rao', phone: '+91 98123 45679'),
            healthDeclared: true,
          ),
        );
    hand.app.router.push(Routes.trailReady).ignore();
    await letSettle(tester);
    await hand.tap('Make the trail promise');
    await hand.tap('Aadhaar');
    await hand.slide();
    launcher.tap(Routes.sos);
    await letSettle(tester, 4);
    expect(hand.app.at, Routes.sos);
    await hand.putDown();
  });

  testWidgets('a booking goes on where it was', (tester) async {
    final (hand, approve) = await applicant(tester);
    hand.app.router.push(Routes.book('gokarna-coast')).ignore();
    await letSettle(tester);
    for (final step in [RegExp('27 Feb'), 'Choose people', 'Add someone else']) {
      await hand.tap(step);
    }
    await hand.type('Full name', 'Salma Khan');
    final page = hand.app.at;
    approve();
    await letSettle(tester, 4);
    await hand.tap('Start');
    expect(hand.app.at, page);
    await hand.sees('Salma Khan');
    await hand.putDown();
  });

  group('a member becomes a leader, whose tabs are others.', () {
    Future<Hand> promoted(WidgetTester tester, Future<void> Function(Hand hand) before) async {
      final hand = await Hand.open(tester, as: DemoAccounts.member, overrides: [withOthers]);
      await before(hand);
      final users = hand.read(usersProvider.notifier);
      asOther(
        hand.app.container,
        DemoAccounts.admin,
        () => users.setRole(DemoAccounts.member, Role.leader),
      );
      await letSettle(tester, 4);
      await hand.tap('Start');
      return hand;
    }

    testWidgets('Explore, from the page of a trek, has a way back to the trek', (tester) async {
      final hand = await promoted(tester, (hand) async {
        await hand.tap('Explore');
        await hand.tap('Brahmatal, Garhwal');
      });
      expect(hand.app.at, Routes.trek('brahmatal'));
      await hand.tap('Compare with another trek');
      await hand.tap('Explore');
      await letSettle(tester, 1);
      expect(tester.takeException(), isNull);
      expect(hand.app.at, Routes.visit(Routes.explore));
      await hand.systemBack();
      expect(hand.app.at, Routes.trek('brahmatal'));
      await hand.putDown();
    });

    testWidgets('a shortcut to the trail leaves their page where it is', (tester) async {
      final launcher = Launcher.install();
      final hand = await promoted(tester, (hand) async {
        await hand.tap('Trail');
        hand.app.router.push(Routes.trek('brahmatal')).ignore();
        await letSettle(tester, 2);
      });
      launcher.tap(Routes.trail);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(hand.app.at, Routes.visit(Routes.trail));
      await hand.systemBack();
      expect(hand.app.at, Routes.trek('brahmatal'));
      await hand.putDown();
    });

    testWidgets('a sheet that was open on a tab does not wait over home', (tester) async {
      final hand = await promoted(tester, (hand) async {
        await hand.tap('Explore');
        await hand.tap('Filters');
        expect(find.byType(BottomSheet).hitTestable(), findsOneWidget);
      });
      await hand.systemBack();
      expect(tester.takeException(), isNull);
      expect(find.byType(BottomSheet).hitTestable(), findsNothing);
      await hand.putDown();
    });
  });

  for (final (who, name, way) in <(String, String, List<Pattern>)>[
    (DemoAccounts.admin, 'the controls', [RegExp('^You'), RegExp('^Controls')]),
    (DemoAccounts.organiser, 'the studio', ['Treks', RegExp('^List a new trek')]),
    (DemoAccounts.leader, 'a sheet on a tab', ['Incidents', RegExp('^Raise an incident')]),
  ]) {
    testWidgets('$name is gone for somebody who is a member now', (tester) async {
      final hand = await Hand.open(tester, as: who, overrides: [withOthers]);
      final users = hand.read(usersProvider.notifier);
      // Nobody takes their own role away.
      const other = DemoAccounts.explorer;
      if (who == DemoAccounts.admin) users.setRole(other, Role.admin);
      for (final step in way) {
        await hand.tap(step);
      }
      asOther(
        hand.app.container,
        who == DemoAccounts.admin ? other : DemoAccounts.admin,
        () => users.setRole(who, Role.member),
      );
      await letSettle(tester, 4);
      await hand.tap('Start');
      expect(hand.app.at, Routes.home);
      await hand.sees(RegExp('^You,'));
      await hand.putDown();
    });
  }
}
