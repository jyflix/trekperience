import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/check_steps.dart';
import 'package:trekperience/features/trail/symptom_check.dart';

import '../support/hand.dart';
import '../support/launcher.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

/// A page that is still busy with the last thing, a flag that goes up or an
/// answer that is being painted, and somebody who has already gone on. What they
/// do now counts, and not what the page had in mind.
void main() {
  setUpAll(loadFonts);

  Offset at(WidgetTester tester, String words) =>
      tester.getCenter(find.text(words).hitTestable().last);

  group('the flag of a walk goes up for 3.2 s, and then its story opens:', () {
    late Launcher launcher;
    setUp(() => launcher = Launcher.install());

    Future<Hand> atTheFlag(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await walkToHarihar(hand);
      await hand.tap('Simulated pace');
      await hand.tap('Simulated pace');
      await letSettle(tester, 15);
      await tester.tap(find.text('Plant the flag'));
      await tester.pump();
      return hand;
    }

    for (final after in [1500, 3000, 3150]) {
      testWidgets('SOS from the icon of the app after $after ms', (tester) async {
        final hand = await atTheFlag(tester);
        await frames(tester, after);
        launcher.tap(Routes.sos);
        await letSettle(tester, 4);
        expect(hand.app.at, Routes.sos, reason: 'They need help, and get a story');
        await hand.back();
        expect(hand.app.at, startsWith('/recap/'), reason: 'The story has waited for them');
        await hand.putDown();
      });
    }

    for (final after in [1500, 3150]) {
      testWidgets('another tab after $after ms', (tester) async {
        final hand = await atTheFlag(tester);
        await frames(tester, after);
        await tester.tap(find.bySemanticsLabel(RegExp('^Campfire')).last);
        await letSettle(tester, 4);
        expect(hand.app.at, Routes.campfire);
        await hand.putDown();
      });
    }
  });

  for (final after in [300, 900, 1500]) {
    testWidgets('a story flies to the fire, and a reminder is opened after $after ms', (
      tester,
    ) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.remind();
      final reminder = hand.app.board.up.first;
      await hand.app.go(Routes.campfire, 2);
      hand.app.router.push(Routes.compose).ignore();
      await letSettle(tester, 2);
      await tester.enterText(find.byType(TextField), 'Knee deep above the tea stall.');
      await letSettle(tester, 1);
      await press(tester, at(tester, 'Share it at the fire'));
      await frames(tester, after);
      hand.app.board.tap(reminder);
      await letSettle(tester, 3);
      expect(hand.app.at, reminder.route, reason: 'It is open, and theirs to close');
      // And the way back leads to the fire, not to a page that is done.
      await hand.systemBack();
      await letSettle(tester, 2);
      expect(hand.app.at, Routes.campfire);
      await hand.putDown();
    });
  }

  group('signing in:', () {
    testWidgets('"Use my mobile number" just after a tap on a person', (tester) async {
      final hand = await Hand.open(tester);
      await hand.app.go(Routes.signIn, 3);
      await press(
        tester,
        tester.getCenter(find.textContaining('Look around as').hitTestable().first),
      );
      await frames(tester, 300);
      await press(tester, at(tester, 'Use my mobile number'));
      await letSettle(tester, 2);
      expect(hand.app.at, Routes.signIn, reason: 'They want to use their own');
      await hand.putDown();
    });

    testWidgets('the number is changed while the code is painted', (tester) async {
      final hand = await Hand.open(tester);
      // Somebody with an account on this phone, which the code opens.
      await hand.app.go(Routes.signIn, 3);
      await hand.tap('Use my mobile number');
      await hand.type('Mobile number', '9812345678');
      await hand.tap('Get a code');
      await hand.type('Code, 4 digits', '2580');
      await letSettle(tester, 2);
      await hand.type('Name', 'Farida Khan');
      await hand.tap('Start as an explorer');
      await hand.openAccounts();
      await hand.tap('Sign out');

      await hand.app.go(Routes.signIn, 3);
      await hand.tap('Use my mobile number');
      await hand.type('Mobile number', '9812345678');
      await hand.tap('Get a code');
      await tester.enterText(find.bySemanticsLabel('Code, 4 digits').last, '2580');
      await frames(tester, 720);
      await press(tester, at(tester, 'Change the number'), holds: 32);
      await letSettle(tester, 2);
      expect(hand.read(currentUserProvider), isNull, reason: 'They went back to the number');
      expect(hand.app.at, Routes.signIn);
      await hand.putDown();
    });

    for (final soon in [64, 400]) {
      testWidgets('back from the number, and there again $soon ms later', (tester) async {
        final app = await WholeApp.start(tester);
        await app.go(Routes.signIn, 3);
        final ask = find.text('Use my mobile number').hitTestable();
        await tester.tap(ask);
        await letSettle(tester, 2);
        await tester.binding.handlePopRoute();
        await frames(tester, soon);
        await tester.tap(ask);
        await letSettle(tester, 2);
        expect(tester.takeException(), isNull);
        expect(find.byType(EditableText).hitTestable(), findsOneWidget);
        expect(find.text('What is your number?'), findsOneWidget);
      });
    }
  });

  for (final (still, after) in [(false, 640), (true, 400)]) {
    final phone = still ? ' without animations' : '';
    testWidgets('the quiz goes on by itself, just as they reach for "Next"$phone', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: still,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.match).ignore();
      await letSettle(tester, 2);
      await press(tester, at(tester, 'A weekend'));
      await frames(tester, after);
      await press(tester, tester.getCenter(find.text('Next').last));
      await letSettle(tester, 2);
      expect(find.text('When would you go?'), findsOneWidget, reason: 'The second question');
      await hand.putDown();
    });
  }

  group('the altitude check goes on by itself after an answer:', () {
    Future<Hand> open(WidgetTester tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      hand.app.router.push(Routes.altitudeCheck).ignore();
      await letSettle(tester, 2);
      await hand.tap('None of these');
      await hand.tap('6 hours or more');
      return hand;
    }

    for (final every in [900, 1300]) {
      testWidgets('a leader who knows the questions answers one every $every ms', (tester) async {
        final hand = await open(tester);
        await letSettle(tester, 1);
        for (final question in Question.values) {
          QuestionStep step() => tester.widget<QuestionStep>(find.byType(QuestionStep).last);
          expect(step().question, question);
          await press(tester, at(tester, question.answers.first));
          await tester.pump();
          expect(step().picked, 0, reason: 'The answer to "${question.name}" was lost');
          await frames(tester, every - 48);
        }
        await letSettle(tester, 2);
        expect(hand.read(symptomChecksProvider).first.score.total, 0);
        await hand.putDown();
      });
    }

    testWidgets('the last one is put right at once', (tester) async {
      final hand = await open(tester);
      for (final question in Question.values.take(3)) {
        await hand.tap(question.answers.first);
        await letSettle(tester, 1);
      }
      final answers = Question.values.last.answers;
      final right = at(tester, answers.first);
      await press(tester, at(tester, answers.last));
      await frames(tester, 380);
      await press(tester, right);
      await letSettle(tester, 3);
      final check = hand.read(symptomChecksProvider).first;
      expect(check.score.total, 0, reason: 'The last word was "${answers.first}"');
      await hand.putDown();
    });

    testWidgets('one is put right a moment too late', (tester) async {
      final hand = await open(tester);
      final [first, second, ...] = Question.values;
      final other = at(tester, first.answers[1]);
      await press(tester, at(tester, first.answers.last));
      await frames(tester, 660);
      // The next question is there, but cannot be seen yet.
      await press(tester, other);
      await frames(tester, 60);
      final step = tester.widget<QuestionStep>(find.byType(QuestionStep).last);
      expect((step.question, step.picked), (second, null), reason: 'Nobody has read it yet');
      await hand.putDown();
    });
  });

  group('the page with the four steps asks for the next one by itself:', () {
    List<String> asked(WidgetTester tester) => [
      for (final sheet in find.byType(BottomSheet).evaluate())
        tester
            .widgetList<Text>(
              find.descendant(
                of: find.byElementPredicate((element) => element == sheet),
                matching: find.byType(Text),
              ),
            )
            .map((text) => text.data)
            .nonNulls
            .first,
    ];

    testWidgets('whoever taps twice on the way there is asked once', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.explorer));
      await pressTwice(tester, tester.getCenter(button('You, next').first));
      await letSettle(tester, 3);
      expect(asked(tester), hasLength(1));
      await hand.putDown();
    });

    for (final after in [200, 400]) {
      testWidgets('another one is tapped while it comes in, after $after ms', (tester) async {
        final hand = await Hand.open(tester, as: accountOf(Role.explorer));
        await press(tester, tester.getCenter(button('You, next').first));
        await frames(tester, after);
        await press(tester, tester.getCenter(button('Your health').first));
        await letSettle(tester, 3);
        expect(asked(tester), ['Your health']);
        await hand.putDown();
      });
    }
  });

  for (final after in [300, 1300, 1600]) {
    testWidgets('a paper is stamped, and "Decided" opened after $after ms', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.admin));
      await hand.app.go(Routes.approvals, 2);
      await lookFor(hand, ApprovalKind.trekListing);
      await press(tester, at(tester, 'Approve'));
      await frames(tester, after);
      await press(tester, at(tester, 'Decided'));
      await letSettle(tester, 3);
      await press(tester, tester.getCenter(find.textContaining('Waiting')));
      await letSettle(tester, 3);
      final approve = find.widgetWithText(SunButton, 'Approve');
      expect(
        tester.widget<SunButton>(approve).onPressed,
        isNotNull,
        reason: 'Nothing is on its way any more',
      );
      await hand.putDown();
    });
  }
}
