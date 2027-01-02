import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/common/open_route.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/booking_flow_screen.dart';
import 'package:trekperience/features/organiser/batch_editor_screen.dart';
import 'package:trekperience/features/prepare/packing_screen.dart';
import 'package:trekperience/features/trek/trek_detail_screen.dart';

import '../support/hand.dart';
import '../support/moments.dart';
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
    // It is still scrolling to the lesson that is next, and listens all the same.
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

  // Pages that differ from another only by what is in the link.
  for (final (what, path, screen, account, ids) in [
    (
      'batch',
      Routes.editBatch,
      BatchEditorScreen,
      DemoAccounts.organiser,
      ('ba-brahmatal-20270115', 'ba-brahmatal-20270131'),
    ),
    ('trek', Routes.trek, TrekDetailScreen, DemoAccounts.member, ('kedarkantha', 'kalsubai')),
    (
      'packing list',
      Routes.packing,
      PackingScreen,
      DemoAccounts.member,
      ('triund', 'dzukou-valley'),
    ),
    (
      'date in a booking',
      (String id) => Routes.book('brahmatal', batchId: id),
      BookingFlowScreen,
      DemoAccounts.member,
      ('ba-brahmatal-20270115', 'ba-brahmatal-20270131'),
    ),
  ]) {
    testWidgets('a link from one $what to another opens a new page', (tester) async {
      final app = await WholeApp.start(tester, as: account);
      await app.go(path(ids.$1), 2);
      final first = tester.element(find.byType(screen));
      app.router.go(path(ids.$2));
      // In the middle of the way from one to the other, and then there.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.takeException(), isNull);
      await letSettle(tester, 1);
      expect(app.at, path(ids.$2));
      expect(tester.element(find.byType(screen)), isNot(same(first)));
      expect(first.mounted, isFalse);
      // Both can be open at once, and the same one twice.
      app.router.push<void>(path(ids.$1)).ignore();
      await letSettle(tester, 1);
      app.router.push<void>(path(ids.$1)).ignore();
      await letSettle(tester, 1);
      expect(tester.takeException(), isNull);
      app.router.pop();
      app.router.pop();
      await letSettle(tester, 1);
      expect(app.at, path(ids.$2));
      await tester.pumpWidget(const SizedBox());
      await letSettle(tester, 1);
    });
  }

  testWidgets('a page stays the same page when nothing about it changed', (tester) async {
    final app = await WholeApp.start(tester, as: DemoAccounts.member);
    await app.go(Routes.trek('kedarkantha'), 2);
    final before = tester.element(find.byType(TrekDetailScreen));
    app.container.read(usersProvider.notifier).updateMe((me) => me.copyWith(city: 'Nashik'));
    app.router.refresh();
    await letSettle(tester, 1);
    expect(tester.element(find.byType(TrekDetailScreen)), same(before));
  });

  group('all tabs are one page, and the one that goes still has them:', () {
    for (final away in [Routes.trek('goechala'), Routes.sos]) {
      for (final after in [16, 120, 300, 440]) {
        testWidgets('home again from $away after $after ms', (tester) async {
          final app = await WholeApp.start(tester, as: DemoAccounts.member);
          await app.go(Routes.home, 4);
          app.router.go(away);
          await frames(tester, after);
          app.router.go(Routes.home);
          await letSettle(tester, 2);
          expect(tester.takeException(), isNull);
          expect(app.at, Routes.home);
          expect(find.byType(RidgeBar).hitTestable(), findsOneWidget);
        });
      }
    }

    // Without animations the page with the people is there at once.
    for (final after in [250, 400, 650]) {
      testWidgets('signed out, and in again after $after ms', (tester) async {
        final hand = await Hand.open(tester, as: DemoAccounts.member);
        hand.app.container
            .read(settingsProvider.notifier)
            .change((all) => all.copyWith(reduceMotion: true));
        await letSettle(tester, 1);
        await hand.openAccounts();
        await tester.tap(find.text('Sign out').hitTestable());
        await frames(tester, after);
        await tester.tap(button('Look around as Stanzin').first);
        await letSettle(tester, 4);
        expect(tester.takeException(), isNull);
        expect(hand.app.at, Routes.home);
        expect(hand.read(currentUserProvider)!.firstName, 'Stanzin');
        await hand.putDown();
      });
    }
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
    for (final path in [Routes.helplines, Routes.sos, Routes.lantern, Routes.compass]) {
      await app.go(path);
      expect(app.at, path);
    }
    expect(tester.takeException(), isNull);
  });
}
