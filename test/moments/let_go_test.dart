import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/admin/paper_stack.dart';
import 'package:trekperience/features/leader/headcount_middle.dart';
import 'package:trekperience/features/organiser/assign_row.dart';
import 'package:trekperience/features/organiser/leader_bench.dart';
import 'package:trekperience/features/trail/walk_controls.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

const _out = 'ba-brahmatal-20270108';

/// Only a finger that is lifted says yes. One that the phone takes away, or that
/// is still down when its page goes, says nothing.
void main() {
  setUpAll(loadFonts);

  group('the slide that cancels a trip:', () {
    Future<(Hand, String, TestGesture)> held(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      final trip = hand.read(nextTripProvider)!.booking.id;
      await hand.app.go(Routes.pass(trip), 3);
      await hand.tap('Cancel this trip');
      return (hand, trip, await holdSlideAtTop(tester));
    }

    Future<void> check(Hand hand, String trip, {required bool cancelled}) async {
      await letSettle(hand.tester, 3);
      expect(hand.tester.takeException(), isNull);
      expect(hand.read(bookingByIdProvider(trip))!.isCancelled, cancelled);
      expect(hand.app.at, Routes.pass(trip), reason: 'Only the sheet was closed');
      await hand.putDown();
    }

    testWidgets('let go at the top', (tester) async {
      final (hand, trip, thumb) = await held(tester);
      await thumb.up();
      await check(hand, trip, cancelled: true);
    });

    testWidgets('a call comes in', (tester) async {
      final (hand, trip, thumb) = await held(tester);
      await thumb.cancel();
      await check(hand, trip, cancelled: false);
    });

    testWidgets('they go back with the other hand', (tester) async {
      final (hand, trip, thumb) = await held(tester);
      await hand.systemBack();
      await thumb.up();
      await check(hand, trip, cancelled: false);
    });

    testWidgets('the other thumb taps "Keep the trip"', (tester) async {
      final (hand, trip, thumb) = await held(tester);
      await tester.tap(find.text('Keep the trip'));
      await letSettle(tester, 1);
      await thumb.up();
      await check(hand, trip, cancelled: false);
    });
  });

  for (final later in [60, 240, 500]) {
    testWidgets('the slide that pays, lifted $later ms after going back a step', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.book('brahmatal', batchId: 'ba-brahmatal-20270225')).ignore();
      await letSettle(tester, 2);
      for (final next in ['Choose people', 'Choose extras', 'Look it over']) {
        await hand.tap(next);
      }
      final before = hand.read(myBookingsProvider).length;
      final thumb = await holdSlideAtTop(tester);
      await tester.binding.handlePopRoute();
      await frames(tester, later);
      await thumb.up();
      await letSettle(tester, 4);
      expect(hand.read(myBookingsProvider), hasLength(before));
      expect(find.text('Look it over').hitTestable(), findsOneWidget);
      await hand.putDown();
    });
  }

  group('the paper of a new trek, held over the right edge:', () {
    Future<(Hand, Approval, TestGesture)> held(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.admin));
      await hand.app.go(Routes.approvals, 2);
      final paper = await lookFor(hand, ApprovalKind.trekListing);
      final desk = tester.getRect(find.byType(PaperStack<Approval>));
      final thumb = await carry(
        tester,
        desk.center - const Offset(80, 60),
        const Offset(210, 0),
        ms: 240,
      );
      await frames(tester, 300);
      return (hand, paper, thumb);
    }

    Future<void> check(Hand hand, Approval paper, Decision decision) async {
      await letSettle(hand.tester, 4);
      expect(hand.tester.takeException(), isNull);
      final now = hand.read(approvalsProvider).firstWhere((one) => one.id == paper.id);
      expect(now.decision, decision);
      await hand.putDown();
    }

    testWidgets('let go', (tester) async {
      final (hand, paper, thumb) = await held(tester);
      await thumb.up();
      await check(hand, paper, Decision.approved);
    });

    testWidgets('a call comes in', (tester) async {
      final (hand, paper, thumb) = await held(tester);
      await thumb.cancel();
      await check(hand, paper, Decision.pending);
    });

    testWidgets('they go back with the other hand', (tester) async {
      final (hand, paper, thumb) = await held(tester);
      await hand.systemBack();
      await thumb.up();
      expect(hand.app.at, Routes.home);
      await check(hand, paper, Decision.pending);
    });
  });

  group('a leader, held over a batch that wants one:', () {
    Future<(Hand, String, TestGesture)> held(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.organiser));
      hand.app.router.push(Routes.assign).ignore();
      await letSettle(tester, 2);
      final from = tester.getCenter(find.byType(LeaderFace).hitTestable().first);
      final to = tester.getCenter(find.byType(AssignRow).hitTestable().first);
      final thumb = await carry(tester, from, to + const Offset(0, 20) - from, ms: 320);
      await frames(tester, 400);
      final row = tester.widget<AssignRow>(find.byWidgetPredicate((w) => w is AssignRow && w.over));
      expect((row.departure.leader, row.clash), (null, null));
      return (hand, row.departure.batch.id, thumb);
    }

    Future<void> check(Hand hand, String batch, Matcher leader) async {
      await letSettle(hand.tester, 3);
      expect(hand.tester.takeException(), isNull);
      expect(hand.read(batchesProvider).firstWhere((one) => one.id == batch).leaderId, leader);
      await hand.putDown();
    }

    testWidgets('let go', (tester) async {
      final (hand, batch, thumb) = await held(tester);
      await thumb.up();
      await check(hand, batch, isNotNull);
    });

    testWidgets('a call comes in', (tester) async {
      final (hand, batch, thumb) = await held(tester);
      await thumb.cancel();
      await check(hand, batch, isNull);
    });

    testWidgets('another finger touches the bench', (tester) async {
      final (hand, batch, thumb) = await held(tester);
      await press(tester, tester.getCenter(find.byType(LeaderFace).hitTestable().last));
      await letSettle(tester, 1);
      expect(
        hand.read(batchesProvider).firstWhere((one) => one.id == batch).leaderId,
        isNull,
        reason: 'The first finger still holds them',
      );
      await thumb.cancel();
      await check(hand, batch, isNull);
    });

    testWidgets('they go back with the other hand', (tester) async {
      final (hand, batch, thumb) = await held(tester);
      await hand.systemBack();
      await thumb.up();
      expect(hand.app.at, Routes.home);
      await check(hand, batch, isNull);
    });
  });

  testWidgets('the story of a walk, pulled down, and they go back with the other hand', (
    tester,
  ) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.journal, 2);
    final entry = Routes.journalEntry('lg-ananya-1');
    hand.app.router.push(entry).ignore();
    await letSettle(tester, 1);
    hand.app.router.push(Routes.recap('lg-ananya-1')).ignore();
    await letSettle(tester, 1);
    final thumb = await carry(tester, const Offset(200, 300), const Offset(0, 260));
    await tester.binding.handlePopRoute();
    await frames(tester, 400);
    await thumb.up();
    await letSettle(tester, 2);
    expect(hand.app.at, entry, reason: 'They closed the story, and not the page below it as well');
    await hand.putDown();
  });

  testWidgets('a thumb rests on a switch, and the other hand opens a reminder', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.leader));
    await hand.app.remind();
    hand.app.router.push(Routes.settings).ignore();
    await letSettle(tester, 2);
    final thumb = await tester.startGesture(
      tester.getCenter(find.byType(Pressable).hitTestable().at(2)),
    );
    await frames(tester, 200);
    hand.app.board.tap(hand.app.board.up.firstWhere((one) => one.route == Routes.roster));
    await letSettle(tester, 2);
    await thumb.up();
    await letSettle(tester, 1);
    expect(tester.takeException(), isNull);
    expect(hand.app.at, Routes.roster);
    await hand.putDown();
  });

  group('two fingers:', () {
    testWidgets('one holds "Hold to finish", and another comes and goes', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await walkToHarihar(hand);
      await hand.tap('Pause');
      await letSettle(tester, 1);
      final plate = tester.getCenter(find.byType(HoldToFinish));
      final holds = await tester.startGesture(plate);
      await frames(tester, 400);
      await press(tester, plate + const Offset(44, 6), holds: 96);
      await frames(tester, 1600);
      await holds.up();
      await letSettle(tester, 1);
      expect(find.text('Keep walking'), findsOneWidget, reason: 'Two seconds are enough');
      await hand.putDown();
    });

    // In the middle of the ring, or as far apart as on the grips of a bicycle. In
    // gloves they wander about while they are down.
    for (final (how, apart, wanders) in [
      ('close together', 36.0, Offset.zero),
      ('far apart', 110.0, Offset.zero),
      ('in gloves', 45.0, const Offset(5, 12)),
    ]) {
      testWidgets('six people are counted with two thumbs in turn, $how', (tester) async {
        final hand = await Hand.open(tester, as: 'u-stanzin');
        await hand.app.go(Routes.headcount(_out), 2);
        await hand.tap('Just count');
        await letSettle(tester, 1);
        final middle = tester.getCenter(find.byType(TapMiddle));
        Future<TestGesture> comesDown(Offset at) async {
          final thumb = await tester.startGesture(at);
          await frames(tester, 48);
          await thumb.moveTo(at + wanders * .6);
          await frames(tester, 48);
          return thumb;
        }

        Future<void> goesUp(TestGesture thumb, Offset at) async {
          await thumb.moveTo(at + wanders);
          await frames(tester, 32);
          await thumb.up();
          await frames(tester, 32);
        }

        for (var i = 0; i < 3; i++) {
          // The next one comes down just before the last has gone up.
          final left = middle - Offset(apart, 0), right = middle + Offset(apart, 0);
          final first = await comesDown(left), second = await comesDown(right);
          await goesUp(first, left);
          await goesUp(second, right);
        }
        await letSettle(tester, 1);
        expect(tester.widget<TapMiddle>(find.byType(TapMiddle)).taps, 6);
        await hand.putDown();
      });
    }

    testWidgets('on a trackpad push a paper off the desk', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.admin));
      await hand.app.go(Routes.approvals, 2);
      final paper = await lookFor(hand, ApprovalKind.trekListing);
      final desk = tester.getCenter(find.byType(PaperStack<Approval>));
      await push(tester, desk - const Offset(80, 60), const Offset(210, 0));
      await letSettle(tester, 4);
      final now = hand.read(approvalsProvider).firstWhere((one) => one.id == paper.id);
      expect(now.decision, Decision.approved);
      await hand.putDown();
    });
  });

  /// Somebody's page, read to its foot. Once the admin has decided it goes up again,
  /// to where the change can be seen.
  Future<void> readDown(WidgetTester tester, Hand hand, String who) async {
    hand.app.router.push(Routes.person(who)).ignore();
    await letSettle(tester, 2);
    final page = find.byType(CustomScrollView).hitTestable().last;
    await tester.fling(page, const Offset(0, -300), 1200);
    await letSettle(tester, 2);
  }

  for (final stays in [true, false]) {
    final how = stays ? 'and stays there' : 'and lets go';
    testWidgets('an admin holds the slide to a new role at the top $how', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.admin));
      final who = accountOf(Role.member);
      await hand.app.go(Routes.people, 2);
      await readDown(tester, hand, who);
      await hand.tap('Change role');
      await hand.tap(RegExp(r'^Trek leader$|^Leader$'));
      final thumb = await holdSlideAtTop(tester);
      if (stays) {
        await hand.systemBack();
        await thumb.up();
      } else {
        // Back at the list before the page has shown what it does. They have
        // decided all the same.
        await thumb.up();
        while (find.byType(SlideToConfirm).hitTestable().evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await frames(tester, 100);
        await tester.binding.handlePopRoute();
      }
      await letSettle(tester, 3);
      expect(hand.read(userByIdProvider(who))!.role, stays ? Role.member : Role.leader);
      await hand.putDown();
    });
  }

  testWidgets('an admin suspends somebody, and goes back at once', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.admin));
    final who = accountOf(Role.member);
    await hand.app.go(Routes.people, 2);
    await readDown(tester, hand, who);
    await hand.tap('Suspend');
    await hand.tap('Abuse at the campfire');
    await letSettle(tester, 1);
    await press(tester, tester.getCenter(find.byType(SunButton).hitTestable().last));
    await frames(tester, 100);
    await tester.binding.handlePopRoute();
    await letSettle(tester, 3);
    expect(hand.app.at, Routes.people);
    expect(hand.read(userByIdProvider(who))!.suspended, isTrue, reason: 'They have said so');
    await hand.putDown();
  });
}
