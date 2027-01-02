import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/ui/trail_mark.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/intro/explorer_home_screen.dart';
import 'package:trekperience/features/intro/explorer_sections.dart';
import 'package:trekperience/features/intro/match_quiz_screen.dart';
import 'package:trekperience/features/intro/match_rules.dart';
import 'package:trekperience/features/intro/onboarding_screen.dart';
import 'package:trekperience/features/intro/ready_draft.dart';
import 'package:trekperience/features/intro/ready_steps.dart';
import 'package:trekperience/features/intro/sign_in_screen.dart';
import 'package:trekperience/features/intro/splash_screen.dart';
import 'package:trekperience/features/intro/trail_ready_screen.dart';
import 'package:trekperience/features/intro/travelling_text.dart';

import '../support/whole_app.dart';

Future<void> press(WidgetTester tester, String label, [int seconds = 2]) async {
  final button = find.text(label, findRichText: true).last;
  await tester.ensureVisible(button);
  await letSettle(tester, 1);
  await tester.tap(button);
  await letSettle(tester, seconds);
}

Future<void> type(WidgetTester tester, int field, String text) async {
  await tester.enterText(find.byType(TextField).at(field), text);
  await tester.pump();
}

/// Whether the keyboard would be open for that field.
bool isAsked(WidgetTester tester, int field) => tester
    .widget<EditableText>(
      find.descendant(of: find.byType(TextField).at(field), matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

/// Scrolls the page itself: the rail of treks scrolls too.
Future<void> scrollTo(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);

/// Gives a phone number and the demo code.
Future<void> signIn(WidgetTester tester, String phone) async {
  await press(tester, 'Use my mobile number');
  await type(tester, 0, phone);
  await press(tester, 'Get a code');
  await type(tester, 0, SignInScreen.demoCode);
  await letSettle(tester);
}

void main() {
  setUpAll(loadFonts);

  group('From the first frame to a member', () {
    testWidgets('a new number walks the whole way', (tester) async {
      final app = await WholeApp.start(tester);
      await letSettle(tester);
      expect(app.at, Routes.welcome);
      for (var stop = 0; stop < 3; stop++) {
        await press(tester, 'Next');
      }
      await press(tester, 'Start');
      expect(app.at, Routes.signIn);

      await press(tester, 'Use my mobile number');
      expect(isAsked(tester, 0), isTrue, reason: 'the keyboard opens for the number');
      await type(tester, 0, '9812345678');
      await press(tester, 'Get a code');
      expect(isAsked(tester, 0), isTrue, reason: 'and goes on to the code');
      await type(tester, 0, '1111');
      await letSettle(tester);
      expect(find.textContaining('That is not the code'), findsOne);
      expect(app.container.read(currentUserProvider), isNull);
      await type(tester, 0, SignInScreen.demoCode);
      await letSettle(tester);
      expect(isAsked(tester, 0), isTrue, reason: 'and to the name');
      await type(tester, 0, 'Farida Khan');
      await press(tester, 'Start as an explorer');
      expect(app.at, Routes.home);
      expect(find.text('Four steps to\u00A0go'), findsOne);

      // The button on home says which step it is, so that one opens at once.
      await press(tester, 'Tell us about you');
      expect(app.at, startsWith(Routes.trailReady));
      expect(find.text('Save'), findsOne);
      // Someone who signed in with a number is not asked for it again.
      expect(find.text('Mobile number'), findsNothing);
      await press(tester, 'Save');
      expect(find.text('Which city do you live in?'), findsOne);
      await type(tester, 1, 'Lucknow');
      await press(tester, 'Save');

      await press(tester, 'Add someone to call');
      await type(tester, 0, 'Salma Khan');
      await press(tester, 'Mother', 1);
      await type(tester, 1, '98123 45678');
      await press(tester, 'Save');
      expect(find.textContaining('That is your own number'), findsOne);
      await type(tester, 1, '98123 45679');
      await press(tester, 'Save');

      await press(tester, 'Answer about your health');
      await press(tester, 'Something my leader should know', 1);
      await press(tester, 'Save', 1);
      expect(find.text('Write down what it is.'), findsOne);
      await type(tester, 0, 'Allergic to penicillin');
      await press(tester, 'O+', 1);
      await press(tester, 'Save');
      expect(app.container.read(roleProvider), Role.explorer);

      await press(tester, 'Make the trail promise');
      final slide = find.text('Slide to promise');
      // Nothing to promise with yet.
      await tester.drag(slide, const Offset(340, 0), kind: PointerDeviceKind.touch);
      await letSettle(tester, 1);
      expect(app.container.read(currentUserProvider)!.idProof, isNull);
      await press(tester, 'Aadhaar', 1);
      await tester.drag(slide, const Offset(340, 0), kind: PointerDeviceKind.touch);
      await letSettle(tester, 4);

      final me = app.container.read(currentUserProvider)!;
      expect(me.role, Role.member);
      expect(me.city, 'Lucknow');
      expect(me.emergency!.phone, '+91 98123 45679');
      expect(me.emergency!.relation, 'Mother');
      expect(me.healthNote, 'Allergic to penicillin');
      expect(me.bloodGroup, 'O+');
      expect(me.idProof, 'Aadhaar');
      expect(me.promisedOn, DateTime(2027, 1, 9));
      // The app says what opened, and leaves a page underneath that makes
      // sense.
      expect(app.at, Routes.roleArrival);
      app.router.pop();
      await letSettle(tester);
      expect(find.text('You are trail-ready'), findsWidgets);
      await press(tester, 'Find a trek');
      expect(app.at, Routes.explore);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Splash', () {
    testWidgets('starts as the launch screen ends: the finished mark, centred', (tester) async {
      await tester.pumpWidget(const SizedBox());
      await pumpScreenOnce(tester);
      final marks = find.bySemanticsLabel('Trekperience');
      expect(marks, findsOne);
      expect(tester.getCenter(marks), tester.getCenter(find.byType(SplashScreen)));
      expect(SplashScreen.markHeight, TrailMarkPainter.box.height);
    });

    testWidgets('a tap skips it, and a known face goes home', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      expect(app.at, Routes.splash);
      await tester.tapAt(const Offset(200, 400));
      await tester.pump();
      expect(app.at, Routes.home);
      await letSettle(tester);
    });

    testWidgets('someone who saw the welcome goes straight to sign-in', (tester) async {
      final app = await WholeApp.start(tester, still: true);
      app.container.read(sessionProvider.notifier).finishWelcome();
      await letSettle(tester);
      expect(app.at, Routes.signIn);
    });
  });

  group('Welcome', () {
    testWidgets('a swipe climbs to the next stop', (tester) async {
      await pumpScreen(tester, const OnboardingScreen(), as: null);
      expect(find.text('Next'), findsOne);
      for (var i = 0; i < 3; i++) {
        await tester.fling(find.byType(OnboardingScreen), const Offset(-220, 0), 900);
        await letSettle(tester);
      }
      expect(find.text('Start'), findsOne);
    });

    testWidgets('Skip goes to sign-in and is not shown again', (tester) async {
      final read = await pumpScreen(tester, const OnboardingScreen(), as: null);
      await press(tester, 'Skip');
      expect(pushed, [Routes.signIn]);
      expect(read.read(sessionProvider).sawWelcome, isTrue);
    });

    testWidgets('promises no SOS that somebody would hear', (tester) async {
      await pumpScreen(tester, const OnboardingScreen(), as: null);
      final words = [
        for (final text in tester.widgetList<TravellingText>(find.byType(TravellingText)))
          text.text,
      ].join(' ');
      expect(words, isNot(contains('reaches them')));
      expect(words, contains('This is a demo'));
      expect(words, contains('an SOS reaches nobody else'));
    });

    testWidgets('help is there before the welcome is over', (tester) async {
      await pumpScreen(tester, const OnboardingScreen(), as: null);
      await press(tester, 'Helplines');
      expect(pushed, [Routes.helplines]);
    });

    testWidgets('seen again from the settings it ends with Done', (tester) async {
      await pumpScreen(tester, const OnboardingScreen(), still: true);
      expect(find.text('Close'), findsOne);
      for (var i = 0; i < 3; i++) {
        await press(tester, 'Next', 1);
      }
      await press(tester, 'Done', 1);
      expect(pushed, [Routes.home]);
    });
  });

  group('Sign in', () {
    testWidgets('a tap on a stone signs in as that person', (tester) async {
      final read = await pumpScreen(tester, const SignInScreen(), as: null);
      await press(tester, 'Trek leader  Stanzin');
      expect(read.read(currentUserProvider)?.id, 'u-stanzin');
      expect(pushed, contains(Routes.home));
    });

    testWidgets('no new people while sign-ups are paused', (tester) async {
      final read = await pumpScreen(tester, const SignInScreen(), as: 'u-kabir');
      read.read(flagsProvider.notifier).set(read.read(flagsProvider).copyWith(newSignups: false));
      read.read(sessionProvider.notifier).signOut();
      await press(tester, 'Use my mobile number');
      await type(tester, 0, '9812345678');
      await press(tester, 'Get a code');
      expect(find.textContaining('New sign-ups are paused'), findsOne);
      expect(read.read(currentUserProvider), isNull);
    });

    testWidgets('a number that is known skips the name', (tester) async {
      final read = await pumpScreen(tester, const SignInScreen(), as: null);
      read.read(sessionProvider.notifier)
        ..signInWithPhone('9812345678', 'Farida Khan')
        ..signOut();
      await signIn(tester, '9812345678');
      expect(read.read(currentUserProvider)?.name, 'Farida Khan');
    });

    testWidgets('a wrong code can be put right while the stones still shake', (tester) async {
      await WholeApp.start(tester);
      await letSettle(tester);
      for (var stop = 0; stop < 3; stop++) {
        await press(tester, 'Next');
      }
      await press(tester, 'Start');
      await press(tester, 'Use my mobile number');
      await type(tester, 0, '9812345678');
      await press(tester, 'Get a code');
      await type(tester, 0, '2581');
      await tester.pump(const Duration(milliseconds: 200));
      await type(tester, 0, '258');
      await letSettle(tester, 1);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        '258',
        reason: 'The shaking does not take away what they have typed since',
      );
      await type(tester, 0, SignInScreen.demoCode);
      await letSettle(tester);
      expect(find.text('Start as an explorer'), findsOne);
    });

    testWidgets('help is there without an account', (tester) async {
      await pumpScreen(tester, const SignInScreen(), as: null);
      await press(tester, 'Helplines');
      expect(pushed, [Routes.helplines]);
    });
  });

  group('Quiz rules', () {
    final every = [
      for (final days in const [1, 2, 5, 7, 30])
        for (var month = 1; month <= 12; month++)
          for (final legs in Legs.values)
            for (final slept in Slept.values)
              for (final home in const [Home.north, Home.south, Home.anywhere])
                for (final wishes in const [
                  <Wish>{},
                  {Wish.snow, Wish.lakes},
                  {Wish.sea},
                  {Wish.forts, Wish.culture},
                ])
                  MatchAnswers(
                    days: days,
                    month: month,
                    legs: legs,
                    slept: slept,
                    home: home,
                    wishes: wishes,
                  ),
    ];

    test('hold for every answer there is', () {
      for (final answers in every) {
        final matches = findMatches(catalogTreks, answers);
        expect(matches, hasLength(3));
        expect({for (final match in matches) match.trek.id}, hasLength(3));
        for (final match in matches) {
          expect(match.trek.isClosed, isFalse, reason: '${match.trek.name} is closed');
          if (answers.isFirstTimer) {
            expect(match.trek.difficulty.index, lessThanOrEqualTo(Difficulty.moderate.index));
          }
          if (answers.slept.metres <= 2500) {
            expect(match.trek.amsRisk, isNot(AmsRisk.high), reason: match.trek.name);
          }
        }
        final inSeason = findMatches(
          catalogTreks,
          answers,
          count: 99,
        ).any((match) => match.trek.isInSeason(answers.month));
        if (inSeason) {
          expect(matches.first.trek.isInSeason(answers.month), isTrue);
        }
      }
    });

    test('a wish decides between treks that fit equally well', () {
      final match = findMatches(
        catalogTreks,
        const MatchAnswers(
          days: 5,
          month: 12,
          legs: Legs.walks,
          slept: Slept.plains,
          wishes: {Wish.sea},
        ),
      ).first;
      expect(match.found, {Wish.sea});
    });

    test('a first night above 3,000 m is pointed out', () {
      final high = catalogTreks.firstWhere(
        (trek) => highestNight(trek) > 3000 && trek.bestMonths.isNotEmpty,
      );
      final answers = MatchAnswers(
        days: 30,
        month: high.bestMonths.first,
        legs: Legs.trekked,
        slept: Slept.plains,
      );
      final match = TrekMatch(
        trek: high,
        fit: Fit.now,
        found: const {},
        seasonFrom: answers.month,
        score: 0,
      );
      expect(
        cautionsFor(match, answers, height: (metres) => '$metres m').join(),
        contains('first night above 3000 m'),
      );
    });

    testWidgets('spares them the same questions when they get trail-ready', (tester) async {
      final read = await pumpScreen(tester, const MatchQuizScreen(), as: 'u-ishaan');
      await press(tester, 'A weekend', 1);
      await letSettle(tester, 1);
      await press(tester, 'Next', 1);
      await press(tester, 'Next', 1);
      await press(tester, 'I trek for days at a time');
      await press(tester, 'The west');
      await press(tester, 'Between 2,500 m and 3,500 m'.replaceAll(' m', '\u00a0m'), 1);
      await press(tester, 'Show my treks');
      final draft = read.read(readyDraftsProvider).of(read.read(currentUserProvider)!);
      expect((draft.slept, draft.experience), (2500, Experience.few));
    });

    test('but leaves alone what they said before', () {
      final me = AppUser(id: 'u-new', name: 'Nila', joined: testNow);
      final known = me.copyWith(
        experience: Experience.seasoned,
        fitness: me.fitness.copyWith(highestSleptM: 3100),
      );
      final drafts = ReadyDrafts()..heard(known, legs: Legs.trekked, slept: Slept.veryHigh);
      expect((drafts.of(known).slept, drafts.of(known).experience), (3100, Experience.seasoned));
      // "In the hills, below 2,500 m" says nothing for certain.
      drafts.heard(me, legs: Legs.strong, slept: Slept.hills);
      expect((drafts.of(me).slept, drafts.of(me).experience), (0, me.experience));
    });

    testWidgets('six answers lead to three treks that can be saved', (tester) async {
      final read = await pumpScreen(tester, const MatchQuizScreen(), as: 'u-ishaan');
      await press(tester, 'A weekend', 1);
      await letSettle(tester, 1);
      await press(tester, 'Next', 1);
      await press(tester, 'Forts', 1);
      await press(tester, 'Next', 1);
      await press(tester, 'A walk now and then');
      await press(tester, 'The west');
      await press(tester, 'In the plains', 1);
      await press(tester, 'Show my treks');
      final before = read.read(savedTreksProvider).length;
      await press(tester, 'Save all three', 1);
      expect(read.read(savedTreksProvider).length, greaterThan(before));
      expect(find.text('See saved treks'), findsOne);
      await press(tester, 'Start again', 1);
      expect(find.text('How many days do you have?'), findsOne);
    });
  });

  group('Trail-ready', () {
    testWidgets('keeps what was typed while somebody looks around elsewhere', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ishaan');
      app.router.push(Routes.trailReady).ignore();
      await letSettle(tester);
      await press(tester, 'Someone to call');
      await type(tester, 0, 'Leela Rao');
      await press(tester, 'Mother', 1);
      await tester.tapAt(const Offset(200, 20));
      await letSettle(tester);
      // Another answer that is saved in between does not wipe it out either.
      await press(tester, 'Your health');
      await press(tester, 'Nothing to declare', 1);
      await press(tester, 'Save');
      app.router.pop();
      await letSettle(tester);
      // Nor does a change made on another page, which is not undone by it.
      app.container.read(usersProvider.notifier).updateMe((me) => me.copyWith(city: 'Nagpur'));

      app.router.push(Routes.trailReady).ignore();
      await letSettle(tester);
      await press(tester, 'Someone to call');
      expect(find.text('Leela Rao'), findsOne);
      await type(tester, 1, '98123 45679');
      await press(tester, 'Save');
      expect(app.container.read(currentUserProvider)!.emergency!.relation, 'Mother');
      await press(tester, 'About you');
      expect(find.text('Nagpur'), findsOne);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('forgets what was typed when they sign out', (tester) async {
      final read = await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
      final me = read.read(currentUserProvider)!;
      read.read(readyDraftsProvider).of(me).contact.text = 'Leela Rao';
      read.read(sessionProvider.notifier)
        ..signOut()
        ..signInAs('u-ishaan');
      expect(read.read(readyDraftsProvider).of(me).contact.text, isEmpty);
    });

    testWidgets('leads back to the trek that somebody wanted to book', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ishaan');
      app.router.push(Routes.trek('rajmachi')).ignore();
      await letSettle(tester);
      await press(tester, 'Get trail-ready to book');
      expect(app.at, Routes.trailReadyFor('rajmachi'));
      app.container.read(usersProvider.notifier).updateMe(_finished);
      await letSettle(tester);
      await press(tester, 'Become a member', 4);

      expect(app.at, Routes.roleArrivalFor('rajmachi'));
      await press(tester, 'Not now');
      expect(app.at, Routes.trailReadyFor('rajmachi'));
      await press(tester, 'Book Rajmachi');
      expect(app.at, Routes.book('rajmachi'));
      app.router.pop();
      await letSettle(tester);
      expect(app.at, Routes.trek('rajmachi'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('or from the arrival itself', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ishaan');
      app.router.push(Routes.book('rajmachi')).ignore();
      await letSettle(tester);
      await press(tester, 'Get trail-ready');
      app.container.read(usersProvider.notifier).updateMe(_finished);
      await letSettle(tester);
      await press(tester, 'Become a member', 4);
      await press(tester, 'Book Rajmachi');
      // The booking that sent them away is open now.
      expect(app.at, Routes.book('rajmachi'));
      expect(find.text('When do you want to go?'), findsOne);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('keeps what was typed when the sheet is swept away', (tester) async {
      await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
      await press(tester, 'Someone to call');
      await type(tester, 0, 'Leela Rao');
      await tester.tapAt(const Offset(200, 20));
      await letSettle(tester);
      expect(find.text('Save'), findsNothing);
      await press(tester, 'Someone to call');
      expect(find.text('Leela Rao'), findsOne);
    });

    testWidgets('a number that has an account cannot be taken', (tester) async {
      final read = await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
      read.read(sessionProvider.notifier)
        ..signInWithPhone('9812345678', 'Farida Khan')
        ..signInAs('u-ishaan');
      await letSettle(tester, 1);
      await press(tester, 'Add your mobile number');
      await type(tester, 1, '9812345678');
      await press(tester, 'Save');
      expect(find.textContaining('already has an account'), findsOne);
      expect(read.read(currentUserProvider)!.phone, isEmpty);
    });

    testWidgets('someone who left after the last step can still become a member', (tester) async {
      final read = await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
      read.read(usersProvider.notifier).updateMe(_finished);
      await letSettle(tester);
      expect(read.read(roleProvider), Role.explorer);
      await press(tester, 'Become a member');
      expect(read.read(roleProvider), Role.member);
    });

    testWidgets('a member can change an answer and keeps the rest', (tester) async {
      final read = await pumpScreen(tester, const TrailReadyScreen());
      final before = read.read(currentUserProvider)!;
      await press(tester, 'Someone to call');
      // The made-up number of a sample person may stay as it is.
      await press(tester, 'Friend', 1);
      await press(tester, 'Save');
      final after = read.read(currentUserProvider)!;
      expect(after.emergency!.relation, 'Friend');
      expect(after.emergency!.phone, before.emergency!.phone);
      expect(after.healthNote, before.healthNote);
      await press(tester, 'ID and a promise');
      expect(find.byType(SlideToConfirm), findsNothing);
    });

    testWidgets('a paused account is told so before the questions', (tester) async {
      final read = await pumpScreen(tester, const TrailReadyScreen(), as: 'u-kabir');
      read.read(usersProvider.notifier).setSuspended('u-ishaan', true);
      read.read(sessionProvider.notifier).signInAs('u-ishaan');
      await letSettle(tester, 1);
      await press(tester, 'Someone to call', 1);
      expect(find.textContaining('Your account is paused'), findsOne);
      expect(find.text('Their name'), findsNothing);
    });

    test('a height is compared with a place that lies near it', () {
      expect(placeNear(8000, catalogTreks), isNull);
      final near = placeNear(1900, catalogTreks)!;
      expect((near.metres - 1900).abs(), lessThanOrEqualTo(150));
    });
  });

  group('Explorer home', () {
    testWidgets('leads to the next step, the quiz and a lesson', (tester) async {
      await pumpScreen(tester, const ExplorerHomeScreen(), as: 'u-ishaan', tab: Routes.home);
      await press(tester, 'Add your mobile number');
      expect(pushed.last, Routes.trailReadyAt('about'));
      await pumpScreen(tester, const ExplorerHomeScreen(), as: 'u-ishaan', tab: Routes.home);
      await scrollTo(tester, find.text('Which trek should I do?'));
      await press(tester, 'Which trek should I do?');
      expect(pushed.last, Routes.match);
      await pumpScreen(tester, const ExplorerHomeScreen(), as: 'u-ishaan', tab: Routes.home);
      await scrollTo(tester, find.text('Altitude sickness'));
      await press(tester, 'Altitude sickness');
      expect(pushed.last, Routes.lesson('altitude-sickness'));
    });

    testWidgets('says when an application is being read', (tester) async {
      final read = await pumpScreen(
        tester,
        const ExplorerHomeScreen(),
        as: 'u-ishaan',
        tab: Routes.home,
      );
      expect(find.textContaining('You asked'), findsNothing);
      read.read(approvalsProvider.notifier).applyForRole(role: Role.leader);
      await letSettle(tester);
      await scrollTo(tester, find.text('You asked to become a trek leader'));
      expect(find.textContaining('An admin is reading it'), findsOne);
    });

    test('first treks have nothing standing in their way, in any month', () {
      for (var month = 1; month <= 12; month++) {
        for (final trek in firstTreks(catalogTreks, month)) {
          expect(trek.beginnerFriendly, isTrue);
          expect(trek.isInSeason(month), isTrue);
          expect(trek.access, isNot(anyOf(Access.closed, Access.restricted)));
          expect(avalancheAlert(trek, month), isFalse);
        }
      }
      expect(firstTreks(catalogTreks, 1), isNotEmpty);
    });
  });

  group('Every screen holds', () {
    final screens = <String, (Widget Function(), List<String?>)>{
      'splash': (SplashScreen.new, [null, 'u-ananya']),
      'welcome': (OnboardingScreen.new, [null, 'u-ananya']),
      'sign in': (SignInScreen.new, [null]),
      'quiz': (MatchQuizScreen.new, _everyone),
      'trail-ready': (TrailReadyScreen.new, _everyone),
      'explorer home': (ExplorerHomeScreen.new, ['u-ishaan']),
    };
    for (final MapEntry(key: name, value: (build, people)) in screens.entries) {
      testWidgets('$name, in the dark and small with large letters', (tester) async {
        for (final who in people) {
          for (final small in [false, true]) {
            await pumpScreen(
              tester,
              build(),
              as: who,
              dark: !small,
              still: small,
              size: small ? const Size(320, 640) : const Size(390, 844),
              textScale: small ? 1.6 : 1,
            );
            expect(tester.takeException(), isNull, reason: '$name as $who, small: $small');
          }
        }
      });
    }
  });
}

const _everyone = ['u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir'];

AppUser _finished(AppUser me) => me.copyWith(
  phone: '+91 98123 45678',
  city: 'Bengaluru',
  emergency: const EmergencyContact(name: 'Leela Rao', phone: '+91 98123 45679'),
  healthDeclared: true,
  idProof: 'Passport',
  promisedOn: DateTime(2026, 12, 30),
);

/// The splash as it is in its very first frame.
Future<void> pumpScreenOnce(WidgetTester tester) async {
  await WholeApp.start(tester);
  expect(find.byType(SplashScreen), findsOne);
}
