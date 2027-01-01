import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/common/open_route.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/whole_app.dart';

void main() {
  for (final role in Role.values) {
    testWidgets('${role.label}: own tabs open, others lead somewhere sensible', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(role));
      final own = Tabs.of(role);
      for (final tab in Tabs.all) {
        await app.go(tab.path);
        final open = {Routes.explore, Routes.learn, Routes.campfire};
        final expected = own.contains(tab)
            ? tab.path
            : open.contains(tab.path) || (tab == Tabs.trail && role == Role.leader)
            ? Routes.visit(tab.path)
            : Routes.home;
        expect(app.at, expected, reason: '${role.name} opens ${tab.path}');
        expect(tester.takeException(), isNull, reason: tab.path);
      }
    });
  }

  testWidgets('a visited tab has a way back to home', (tester) async {
    final app = await WholeApp.start(tester, as: DemoAccounts.member);
    await app.go(Routes.home);
    app.router.go(Routes.learn);
    await letSettle(tester, 1);
    expect(app.at, Routes.visit(Routes.learn));
    expect(app.router.canPop(), isTrue);
    await tester.tap(find.bySemanticsLabel('Back').hitTestable().first);
    await letSettle(tester, 1);
    expect(app.at, Routes.home);
    expect(find.byType(RidgeBar), findsOneWidget);
  });

  testWidgets('a path known only at run time switches tabs or opens on top', (tester) async {
    final app = await WholeApp.start(tester, as: DemoAccounts.leader);
    await app.go(Routes.home);
    final context = tester.element(find.byType(RidgeBar));
    openRoute(context, Routes.roster);
    await letSettle(tester, 1);
    expect(app.at, Routes.roster);
    expect(app.router.canPop(), isFalse);
    openRoute(context, Routes.campfire);
    await letSettle(tester, 1);
    expect(app.router.canPop(), isTrue);
    app.router.pop();
    await letSettle(tester, 1);
    expect(app.at, Routes.roster);
  });

  testWidgets('a desk stays shut for whoever does not sit at it', (tester) async {
    final app = await WholeApp.start(tester, as: DemoAccounts.member);
    for (final path in [
      Routes.scan,
      Routes.newBatch,
      Routes.studio,
      Routes.payouts,
      Routes.controls,
      Routes.audit,
      Routes.person(DemoAccounts.leader),
    ]) {
      await app.go(path);
      expect(app.at, Routes.home, reason: path);
    }
    app.signInAs(DemoAccounts.admin);
    await letSettle(tester, 1);
    await app.go(Routes.audit);
    expect(app.at, Routes.audit);
  });

  testWidgets('signed out: help is open, the rest waits at the door', (tester) async {
    final app = await WholeApp.start(tester);
    await app.go(Routes.explore);
    expect(app.at, Routes.welcome);
    app.container.read(sessionProvider.notifier).finishWelcome();
    await app.go(Routes.explore);
    expect(app.at, Routes.signIn);
    for (final path in [Routes.helplines, Routes.lantern, Routes.compass]) {
      await app.go(path);
      expect(app.at, path);
    }
    expect(tester.takeException(), isNull);
  });
}
