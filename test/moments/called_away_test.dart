import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/scene_hero.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/reminders/reminders.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/trail_screen.dart';

import '../support/hand.dart';
import '../support/launcher.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

const _out = 'ba-brahmatal-20270108';

/// A reminder, a shortcut on the icon or a button on another page leads away from
/// whatever is open. What they asked for lies on top, and the way back holds.
void main() {
  setUpAll(loadFonts);

  late Launcher launcher;
  setUp(() => launcher = Launcher.install());

  void phoneIs(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  void putAway(WidgetTester tester) => phoneIs(tester, [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);

  void takeOut(WidgetTester tester) => phoneIs(tester, [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  /// A reminder of the roster that was put up for a leader, and is still on the
  /// lock screen when an organiser has the phone. They have no such page.
  Future<Reminder> leftOver(WholeApp app) async {
    await app.go(Routes.home, 2);
    await app.remind();
    final told = app.board.up.firstWhere((reminder) => reminder.route == Routes.roster);
    app.signInAs(accountOf(Role.organiser));
    await app.go(Routes.home, 4);
    return told;
  }

  group('home never lies on top of a page:', () {
    testWidgets('a reminder for somebody who has no such page', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.leader));
      final told = await leftOver(app);
      app.router.push(Routes.settings).ignore();
      await letSettle(tester, 2);
      app.board.tap(told);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Kedar Ridge Treks').hitTestable(), findsOneWidget);
      expect(app.router.canPop(), isFalse);
    });

    testWidgets('nor does a sheet over home', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.leader));
      final told = await leftOver(app);
      await app.go(Routes.batches, 2);
      await tester.tap(find.bySemanticsLabel(RegExp('^Brahmatal')).hitTestable().first);
      await letSettle(tester, 1);
      expect(find.byType(BottomSheet).hitTestable(), findsOneWidget);
      app.board.tap(told);
      await letSettle(tester, 3);
      expect(tester.takeException(), isNull);
      expect(app.at, Routes.home);
      expect(find.byType(BottomSheet).hitTestable(), findsNothing);
    });

    testWidgets('a member opens what they were told as a leader', (tester) async {
      final leader = accountOf(Role.leader);
      final app = await WholeApp.start(tester, as: accountOf(Role.admin));
      await app.go(Routes.home, 2);
      app.container.read(usersProvider.notifier).setRole(leader, Role.member);
      app.signInAs(leader);
      await letSettle(tester, 6);
      // The page that says what they are now.
      await app.go(Routes.home, 2);
      app.router.push(Routes.notifications).ignore();
      await letSettle(tester, 2);
      final old = app.container.read(myNoticesProvider).firstWhere((n) => n.route == Routes.roster);
      await tester.ensureVisible(find.text(old.title).first);
      await letSettle(tester, 1);
      await tester.tap(find.text(old.title).first);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect((app.at, app.router.canPop()), (Routes.home, false));
    });

    testWidgets('nor a walk on top of itself', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.leader));
      await app.go(Routes.home, 2);
      await app.container.read(liveTrekProvider.notifier).start('triund', simulated: true);
      await app.go(Routes.trail, 2);
      launcher.tap(Routes.trail);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(find.byType(TrailScreen, skipOffstage: false), findsOneWidget);
      await tester.binding.handlePopRoute();
      await letSettle(tester, 2);
      expect(app.at, Routes.home);
    });
  });

  group('a story is half written,', () {
    const words = 'Snow to the knee above the last camp today.';

    Future<void> write(WholeApp app) async {
      app.router.push(Routes.compose).ignore();
      await letSettle(app.tester, 2);
      await app.tester.enterText(find.byType(EditableText).hitTestable().last, words);
      await letSettle(app.tester, 1);
    }

    testWidgets('and a reminder has nothing to show', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.leader));
      final told = await leftOver(app);
      await write(app);
      app.board.tap(told);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(app.at, Routes.compose);
      expect(find.text(words).hitTestable(), findsOneWidget);
    });

    testWidgets('and a shortcut leads to a tab', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.member));
      await app.go(Routes.campfire, 3);
      await write(app);
      for (final answer in ['Keep writing', 'Leave']) {
        // The helplines lie over the story, and go for the question.
        app.router.push(Routes.helplines).ignore();
        await letSettle(tester, 2);
        launcher.tap(Routes.trail);
        await letSettle(tester, 2);
        expect(tester.takeException(), isNull);
        expect(find.text('Leave without sharing?').hitTestable(), findsOneWidget);
        await tester.tap(find.text(answer).hitTestable());
        await letSettle(tester, 2);
        expect(tester.takeException(), isNull);
        final stays = answer == 'Keep writing';
        expect(app.at, stays ? Routes.compose : Routes.trail);
        expect(find.text(words).hitTestable(), stays ? findsOneWidget : findsNothing);
      }
    });
  });

  for (final (role, page, tab) in [
    (Role.member, Routes.editProfile, Routes.trail),
    (Role.organiser, Routes.editBatch('ba-brahmatal-20270115'), Routes.batches),
  ]) {
    testWidgets('$page is changed, and a shortcut leads to $tab', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(role));
      await app.go(Routes.home, 2);
      app.router.push(page).ignore();
      await letSettle(tester, 2);
      final field = find.byType(EditableText, skipOffstage: false).first;
      await tester.ensureVisible(field);
      await tester.enterText(field, '7000');
      await letSettle(tester, 1);
      launcher.tap(tab);
      await letSettle(tester, 2);
      expect(app.at, page);
      await tester.tap(find.text('Leave without saving').hitTestable());
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect((app.at, app.router.canPop()), (tab, false));
    });
  }

  testWidgets('somebody calls for help, and a reminder has nothing to show', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.leader));
    final told = await leftOver(app);
    app.router.push(Routes.sos).ignore();
    await letSettle(tester, 3);
    app.board.tap(told);
    await letSettle(tester, 2);
    expect(tester.takeException(), isNull);
    expect(app.at, Routes.sos);
  });

  testWidgets('no sheet lies over what a shortcut opens', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    await app.go(Routes.explore, 3);
    await tester.tap(find.text('Filters').hitTestable());
    await letSettle(tester, 1);
    expect(find.byType(BottomSheet).hitTestable(), findsOneWidget);
    for (final route in [Routes.sos, Routes.trail]) {
      putAway(tester);
      await frames(tester, 200);
      takeOut(tester);
      launcher.tap(route);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(app.at, route);
      expect(find.byType(BottomSheet).hitTestable(), findsNothing);
    }
  });

  group('the list of heights is open over night,', () {
    Future<WholeApp> nextMorning(WidgetTester tester) async {
      var now = DateTime(2027, 1, 9, 18, 40);
      final app = await WholeApp.start(tester, as: accountOf(Role.leader), clock: () => now);
      await app.go(Routes.home, 2);
      app.router.push(Routes.health(_out)).ignore();
      await letSettle(tester, 2);
      await tester.tap(find.bySemanticsLabel(RegExp(r'^At .*\. Change$')).hitTestable().first);
      await letSettle(tester, 2);
      putAway(tester);
      now = DateTime(2027, 1, 10, 7, 10);
      takeOut(tester);
      // The page looks at the clock twice a minute, and begins a new round.
      await letSettle(tester, 31);
      expect(find.text('Where are you now?'), findsOneWidget);
      return app;
    }

    testWidgets('and there when they come back from the scanner', (tester) async {
      final app = await nextMorning(tester);
      launcher.tap(Routes.scan);
      await letSettle(tester, 2);
      expect(app.at, Routes.scan);
      await tester.binding.handlePopRoute();
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Where are you now?').hitTestable(), findsOneWidget);
    });

    testWidgets('and sinks whole when its page goes as well', (tester) async {
      final app = await nextMorning(tester);
      await tester.tapAt(const Offset(60, 60));
      await frames(tester, 64);
      await tester.binding.handlePopRoute();
      await letSettle(tester, 1);
      expect(tester.takeException(), isNull);
      expect(app.at, Routes.home);
    });
  });

  testWidgets('a report is half written, and a reminder takes its post away', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.leader));
    await app.go(Routes.home, 2);
    await app.remind();
    app.router.push(Routes.post('po-packing')).ignore();
    await letSettle(tester, 2);
    await tester.tap(find.bySemanticsLabel('More about this post').hitTestable().first);
    await letSettle(tester, 1);
    await tester.tap(find.text('Report this post').hitTestable());
    await letSettle(tester, 2);
    app.board.tap(app.board.up.firstWhere((one) => one.route == Routes.roster));
    await letSettle(tester, 2);
    expect(tester.takeException(), isNull);
    expect(app.at, Routes.roster);
  });

  testWidgets('a trek is half written, and the draft says goodbye', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.organiser));
    await app.go(Routes.catalogue, 2);
    app.router.push(Routes.studio).ignore();
    await letSettle(tester, 2);
    await tester.enterText(find.byType(EditableText).first, 'Har Ki Dun');
    await letSettle(tester, 1);
    launcher.tap(Routes.desk);
    await letSettle(tester, 2);
    expect(tester.takeException(), isNull);
    expect(app.at, Routes.desk);
    expect(find.text('Your draft is kept. You find it under Your treks.'), findsOneWidget);
  });

  testWidgets('a message on the page of a call for help goes with it', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    await app.go(Routes.home, 2);
    app.router.push(Routes.sos).ignore();
    await letSettle(tester, 2);
    await press(tester, tester.getCenter(find.byType(HoldToConfirm)), holds: 3600);
    await letSettle(tester, 3);
    expect(app.container.read(mySosProvider), isNotNull);
    final copy = find.bySemanticsLabel('Copy all of it');
    await Scrollable.ensureVisible(tester.element(copy.first), alignment: .5);
    await letSettle(tester, 1);
    await tester.tap(copy.hitTestable().first);
    await letSettle(tester, 1);
    expect(find.text('Copied'), findsWidgets);
    await tester.binding.handlePopRoute();
    await letSettle(tester, 2);
    expect(tester.takeException(), isNull, reason: 'Two of them would fly to the next page');
    expect(app.at, Routes.home);
  });

  group('"Undo"', () {
    for (final isSent in [false, true]) {
      testWidgets(isSent ? 'is no use once the trek is sent' : 'puts the day back into a trek', (
        tester,
      ) async {
        final hand = await Hand.open(tester, as: accountOf(Role.organiser));
        final studio = hand.app.container.read(studioDraftProvider.notifier)
          ..put(wholeTrek)
          ..go(StudioStep.walk);
        hand.app.router.push(Routes.studio).ignore();
        await letSettle(tester, 2);
        await hand.tap('Day 2');
        await hand.tap('Remove day 2');
        await letSettle(tester, 1);
        expect(hand.read(studioDraftProvider).days, hasLength(2));
        final undo = find.text('Undo').hitTestable();
        expect(undo, findsOneWidget);
        if (isSent) {
          studio.go(StudioStep.send);
          await letSettle(tester, 1);
          await hand.tap('Send it to an admin');
          await letSettle(tester, 2);
          expect(find.text('Test Ridge is sent'), findsWidgets);
        }
        if (undo.evaluate().isNotEmpty) await tester.tap(undo);
        await letSettle(tester, 1);
        if (isSent) {
          expect(hand.read(waitingDraftProvider), isNull, reason: 'It is with the admin');
        } else {
          expect(hand.read(studioDraftProvider).days.map((day) => day.key), [1, 2, 3]);
        }
        await hand.putDown();
      });
    }

    testWidgets('speaks of the last one who was ticked, however fast', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.leader));
      await app.go(Routes.roster, 3);
      final away = find.bySemanticsLabel(RegExp('is not here yet. Check in'));
      await Scrollable.ensureVisible(tester.element(away.first), alignment: .2);
      await letSettle(tester, 1);
      final [first, second, third] = [
        for (final i in [0, 1, 2])
          tester.getSemantics(away.at(i)).label.split(' is not here').first,
      ];
      Finder box(String name) => find.bySemanticsLabel(RegExp('^$name is '));
      await tester.tap(box(first));
      await letSettle(tester, 3);
      await tester.tap(box(second));
      await frames(tester, 180);
      await tester.tap(box(third));
      await letSettle(tester, 3);
      expect(find.text('${third.split(' ').first} is here'), findsOneWidget);
      await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
      await letSettle(tester, 1);
      expect(tester.getSemantics(box(second)).label, contains('is here'));
      expect(tester.getSemantics(box(third)).label, contains('not here yet'));
    });
  });

  for (final apart in [64, 240]) {
    testWidgets('two thumbs on two treks, lifted $apart ms apart', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.member));
      await app.go(Routes.home, 2);
      app.router.push(Routes.season).ignore();
      await letSettle(tester, 2);
      await tester.drag(find.byType(CustomScrollView).hitTestable().last, const Offset(0, -260));
      await letSettle(tester, 1);
      final cards = find.byType(TrekStone).hitTestable();
      final one = tester.getCenter(cards.at(0)), two = tester.getCenter(cards.at(1));
      final thumb = await tester.startGesture(two);
      await frames(tester, 64);
      await tester.tapAt(one);
      await frames(tester, apart);
      await thumb.up();
      await letSettle(tester, 2);
      while (app.at != Routes.season) {
        await tester.binding.handlePopRoute();
        await letSettle(tester, 1);
      }
      // And once more, with one finger.
      await tester.tapAt(one);
      await letSettle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(app.at, startsWith('/trek/'));
      final picture = find.byWidgetPredicate((w) => w is SceneHero && w.card == null);
      expect(
        find.descendant(of: picture, matching: find.byType(Diorama)),
        findsOneWidget,
        reason: 'The page has its picture, which has flown there from the card',
      );
    });
  }
}
