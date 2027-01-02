import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/climb_plan.dart';
import 'package:trekperience/data/seed/incidents.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/booking_ridge.dart';
import 'package:trekperience/features/discover/season_dial.dart';
import 'package:trekperience/features/leader/incident_hill.dart';
import 'package:trekperience/features/organiser/season_board.dart';
import 'package:trekperience/features/prepare/gear_glyph.dart';
import 'package:trekperience/features/prepare/packing_rows.dart';
import 'package:trekperience/features/you/journal_skyline.dart';
import 'package:trekperience/features/you/passport_book.dart';
import 'package:trekperience/features/you/seen_stamps.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

/// Something moves by itself, and a finger comes down on it: most often only to
/// scroll on. What it was showing is there afterwards all the same.
void main() {
  setUpAll(loadFonts);

  group('the hills of the journal come up:', () {
    const whole = '7,879 m climbed 97 km on foot 4 treks done';

    Future<(Hand, double)> open(WidgetTester tester, int after) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.go(Routes.you, 2);
      hand.app.router.push(Routes.journal).ignore();
      await frames(tester, after);
      return (hand, tester.getRect(find.byType(JournalSkyline)).bottom - 90);
    }

    String said(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(JournalSkyline), matching: find.byType(Text)),
      ))
        text.data ?? text.textSpan!.toPlainText(),
    ].join(' ');

    for (final after in [500, 1000, 2000]) {
      testWidgets('a scroll that begins on them after $after ms', (tester) async {
        final (hand, low) = await open(tester, after);
        await stroke(tester, Offset(300, low), const Offset(0, -200));
        await letSettle(tester, 4);
        await stroke(tester, const Offset(195, 300), const Offset(0, 300));
        await letSettle(tester, 2);
        expect(said(tester), whole, reason: 'All of it adds up');
        await hand.putDown();
      });
    }

    for (final after in [700, 1200]) {
      testWidgets('a finger that slides the walker back after $after ms', (tester) async {
        final (hand, low) = await open(tester, after);
        await stroke(tester, Offset(120, low), const Offset(220, 0));
        await letSettle(tester, 4);
        expect(said(tester), isNot(whole), reason: 'They have gone back in time');
        await hand.putDown();
      });
    }
  });

  group('the passport opens by itself:', () {
    Future<Hand> open(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.go(Routes.you, 2);
      hand.app.router.push(Routes.passport).ignore();
      await frames(tester, 900);
      return hand;
    }

    for (final (how, by) in [
      ('a touch', Offset.zero),
      ('a scroll down the page', const Offset(0, -96)),
    ]) {
      testWidgets('$how meanwhile', (tester) async {
        final hand = await open(tester);
        await stroke(tester, tester.getCenter(find.byType(PassportBook)), by);
        await letSettle(tester, 6);
        expect(
          find.descendant(
            of: find.byType(PassportBook),
            matching: find.textContaining(RegExp(r'^Page \d+ of \d+$')),
          ),
          findsOneWidget,
          reason: 'It is open',
        );
        expect(hand.read(seenStampsProvider), isNotEmpty, reason: 'The new stamps have landed');
        await hand.putDown();
      });
    }
  });

  group('the hill of the training comes down to this week:', () {
    for (final after in [500, 1200]) {
      for (final (how, by) in [
        ('a touch', Offset.zero),
        ('a scroll down the page', const Offset(0, -140)),
      ]) {
        testWidgets('$how after $after ms', (tester) async {
          final hand = await Hand.open(tester, as: accountOf(Role.explorer));
          hand.app.router.push(Routes.training).ignore();
          await frames(tester, after);
          await stroke(tester, const Offset(220, 260), by);
          await letSettle(tester, 4);
          expect(_week(tester), 'Week 1', reason: 'Nobody has turned to another one');
          await hand.putDown();
        });
      }
    }

    testWidgets('the last session of the week is ticked, and on with the scrolling', (
      tester,
    ) async {
      final hand = await Hand.open(tester, as: accountOf(Role.explorer));
      hand.app.router.push(Routes.training).ignore();
      await letSettle(tester, 5);
      for (final session in ClimbPlan.weeks.first.sessions) {
        await hand.tap(session.title);
      }
      pageOnTop(tester)!.jumpTo(0);
      await letSettle(tester, 3);
      await stroke(tester, const Offset(220, 260), const Offset(0, -140));
      await letSettle(tester, 4);
      expect(_week(tester), 'Week 1');
      await hand.putDown();
    });
  });

  group('the board of the season comes in from five weeks ago:', () {
    Future<(Hand, Offset)> open(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.organiser));
      await tester.tap(find.bySemanticsLabel(RegExp('^Batches')).last);
      await frames(tester, 600);
      final board = tester.getRect(find.byType(SeasonBoard));
      return (hand, Offset(200, board.bottom - 60));
    }

    testWidgets('a scroll down the page that begins on it', (tester) async {
      final (hand, at) = await open(tester);
      await stroke(tester, at, const Offset(0, -200));
      await letSettle(tester, 3);
      expect(find.text('This week').hitTestable(), findsOneWidget);
      await hand.putDown();
    });

    testWidgets('a finger that slides it has it', (tester) async {
      final (hand, at) = await open(tester);
      await stroke(tester, at, const Offset(150, 0));
      await letSettle(tester, 3);
      expect(find.bySemanticsLabel('Back to this week'), findsOneWidget);
      await hand.putDown();
    });
  });

  for (final later in [100, 300]) {
    testWidgets('the wheel of the year is flung on, and caught $later ms later', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.season).ignore();
      await letSettle(tester, 3);
      final wheel = tester.getRect(find.byType(SeasonDial));
      final year = tester.widget<SeasonDial>(find.byType(SeasonDial)).year;
      Offset rim(double angle) =>
          wheel.center + Offset(math.cos(angle), math.sin(angle)) * (wheel.width / 2 - 22);

      // From half past four to three o'clock in a tenth of a second.
      final thumb = await tester.startGesture(rim(math.pi / 4));
      for (var i = 1; i <= 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await thumb.moveTo(
          rim(math.pi / 4 * (1 - i / 6)),
          timeStamp: Duration(milliseconds: 16 * i),
        );
      }
      await thumb.up(timeStamp: const Duration(milliseconds: 100));
      await frames(tester, later);
      final caught = year.at.value;
      await press(tester, rim(0), holds: 96);
      await letSettle(tester, 2);
      expect(year.at.value, closeTo(caught, 1), reason: 'They have stopped it');

      // At rest, a tap there brings that month to the top.
      final before = year.at.value.round();
      await press(tester, rim(0));
      await letSettle(tester, 2);
      expect(year.at.value, closeTo(before + 3, .01));
      await hand.putDown();
    });
  }

  for (final after in [150, 600]) {
    testWidgets('a thing flies back to the packing list, and is ticked after $after ms', (
      tester,
    ) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.go(Routes.packing('kedarkantha'), 3);
      pageOnTop(tester)!.jumpTo(260);
      await letSettle(tester, 1);
      final item = tester
          .widgetList<PackRow>(find.byType(PackRow).hitTestable())
          .where((row) => !row.packed)
          .elementAt(1)
          .item;
      final line = find.byWidgetPredicate((w) => w is PackRow && w.item.id == item.id);
      bool isPacked() => tester.widget<PackRow>(line).packed;

      // Lifted, and let go beside the bag.
      final finger = await tester.startGesture(tester.getCenter(line));
      await frames(tester, 300);
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(4, 9));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await frames(tester, after);
      await press(tester, tester.getCenter(line));
      await letSettle(tester, 2);
      expect(isPacked(), isTrue);
      await press(tester, tester.getCenter(line));
      await letSettle(tester, 2);
      expect(isPacked(), isFalse);
      final glyph = find.descendant(of: line, matching: find.byType(GearGlyph));
      expect(tester.widget<GearGlyph>(glyph).gone, isFalse, reason: 'It is back on the list');
      await hand.putDown();
    });
  }

  for (final (name, from, to) in [
    ('on its side', const Size(800, 1280), const Size(1280, 800)),
    ('upright', const Size(1280, 800), const Size(800, 1280)),
  ]) {
    testWidgets('a tablet is turned $name just after "Choose extras"', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.book('brahmatal', batchId: 'ba-brahmatal-20270225')).ignore();
      tester.view.physicalSize = from * tester.view.devicePixelRatio;
      await letSettle(tester, 2);
      await hand.tap('Choose people');
      await press(tester, tester.getCenter(find.text('Choose extras')));
      await frames(tester, 320);
      tester.view.physicalSize = to * tester.view.devicePixelRatio;
      await letSettle(tester, 3);
      expect(
        tester.widget<PageView>(find.byType(PageView).last).controller!.page,
        tester.widget<BookingRidge>(find.byType(BookingRidge)).reached,
        reason: 'The ridge says one stop, and the page another',
      );
      await hand.putDown();
    });
  }

  testWidgets('a tablet is turned on the helplines, and their name goes along', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    tester.view.physicalSize = const Size(768, 1024) * tester.view.devicePixelRatio;
    await letSettle(tester, 1);
    await hand.app.go(Routes.helplines, 2);
    double left(String words) => tester.getTopLeft(find.text(words).last).dx;
    final before = left('Helplines');
    expect(before, left('Tap to call, anywhere in India'));
    tester.view.physicalSize = const Size(1024, 768) * tester.view.devicePixelRatio;
    await letSettle(tester, 2);
    expect(left('Helplines'), isNot(before), reason: 'A wide page has wider margins');
    expect(left('Helplines'), left('Tap to call, anywhere in India'));
    await hand.putDown();
  });

  testWidgets('a call is seen and answered before the picture has caught up', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.leader));
    hand.app.router.push(Routes.incident(batchIncidentId)).ignore();
    await frames(tester, 600);
    for (var i = 0; i < 2; i++) {
      await press(tester, tester.getCenter(find.text('Answer the call').hitTestable().last));
      await frames(tester, 650);
    }
    await letSettle(tester, 6);
    final call = hand.read(incidentByIdProvider(batchIncidentId))!;
    expect(call.status, IncidentStatus.responding);
    expect(_howFar(tester), closeTo(call.status.index, .01), reason: 'Help has set off');
    await hand.putDown();
  });
}

/// The week that is open in the training.
String _week(WidgetTester tester) => tester
    .widgetList<Text>(find.textContaining(RegExp(r'^Week \d+$')))
    .map((text) => text.data!)
    .last;

/// How far the small party in the picture of an incident has come, in steps of
/// [IncidentStatus].
double _howFar(WidgetTester tester) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: find.byType(IncidentHill), matching: find.byType(CustomPaint)),
    )
    .map((paint) => paint.painter)
    .whereType<SlopePainter>()
    .single
    .story
    .value;
