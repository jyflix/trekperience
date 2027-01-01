import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/motion/pages.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/intro/climb_view.dart';
import 'package:trekperience/features/intro/explorer_home_screen.dart';
import 'package:trekperience/features/intro/match_land.dart';
import 'package:trekperience/features/intro/match_quiz_screen.dart';
import 'package:trekperience/features/intro/match_rules.dart';
import 'package:trekperience/features/intro/onboarding_screen.dart';
import 'package:trekperience/features/intro/quiz_land.dart';
import 'package:trekperience/features/intro/sign_in_screen.dart';
import 'package:trekperience/features/intro/splash_screen.dart';
import 'package:trekperience/features/intro/trail_ready_screen.dart';

import '../support/app.dart';
import '../support/reading.dart';

/// The first screens in the order the app opens them, from the very first
/// frame, with the app's own page transitions.
Future<ProviderContainer> openIntro(
  WidgetTester tester, {
  String? as,
  bool sawWelcome = false,
  bool dark = false,
  bool still = false,
  DateTime? now,
}) async {
  usePhone(tester);
  tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
  muteSensors();
  Haptics.enabled = false;
  final container = ProviderContainer(
    overrides: [
      jsonStoreProvider.overrideWithValue(MemoryJsonStore()),
      clockProvider.overrideWithValue(() => now ?? testNow),
    ],
  );
  addTearDown(container.dispose);
  if (sawWelcome) container.read(sessionProvider.notifier).finishWelcome();
  if (as != null) container.read(sessionProvider.notifier).signInAs(as);
  GoRoute fog(String path, Widget child) => GoRoute(
    path: path,
    pageBuilder: (_, state) => FogPage(key: state.pageKey, child: child),
  );
  final router = GoRouter(
    routes: [
      fog(Routes.splash, const SplashScreen()),
      fog(Routes.welcome, const OnboardingScreen()),
      fog(Routes.signIn, const SignInScreen()),
      fog(Routes.home, const ExplorerHomeScreen()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: dark ? TrailTheme.dark : TrailTheme.day,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
      ),
    ),
  );
  return container;
}

void main() {
  setUpAll(loadFonts);

  Future<void> film(WidgetTester tester, String name) async {
    await shoot(tester, '${name}_0000', scale: 1.4);
    var at = 0;
    for (final ms in [200, 350, 500, 650, 800, 1000, 1250, 1600, 2000, 2500]) {
      while (at < ms) {
        at += 50;
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shoot(tester, '${name}_${'$ms'.padLeft(4, '0')}', scale: 1.4);
    }
  }

  testWidgets('splash first time', (tester) async {
    await openIntro(tester);
    await film(tester, 'intro_splash_new');
  });

  testWidgets('splash signed in', (tester) async {
    await openIntro(tester, as: 'u-ananya', dark: true);
    await film(tester, 'intro_splash_in');
  });

  testWidgets('climb', (tester) async {
    final climb = ValueNotifier<double>(0);
    addTearDown(climb.dispose);
    await pumpScreen(tester, ClimbView(climb: climb), as: null);
    for (final u in [0.0, .5, 1.0, 1.5, 2.0, 2.5, 3.0]) {
      climb.value = u;
      await tester.pump(const Duration(milliseconds: 16));
      await shoot(tester, 'intro_climb_${(u * 10).round()}', scale: 1.4);
    }
  });

  testWidgets('welcome', (tester) async {
    await pumpScreen(tester, const OnboardingScreen(), as: null);
    await shoot(tester, 'intro_welcome_0');
    for (var stop = 1; stop <= 3; stop++) {
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 560));
      await shoot(tester, 'intro_welcome_${stop - 1}_half');
      await letSettle(tester);
      await shoot(tester, 'intro_welcome_$stop');
    }
  });

  testWidgets('small welcome', (tester) async {
    await pumpScreen(
      tester,
      const OnboardingScreen(),
      as: null,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'intro_welcome_small_0');
    for (var stop = 1; stop <= 3; stop++) {
      await tester.tap(find.text('Next'));
      await letSettle(tester, 1);
      await shoot(tester, 'intro_welcome_small_$stop');
    }
  });

  testWidgets('welcome again', (tester) async {
    await pumpScreen(tester, const OnboardingScreen(), size: const Size(412, 915), dark: true);
    await shoot(tester, 'intro_welcome_again_0');
    for (var stop = 1; stop <= 3; stop++) {
      await tester.tap(find.text('Next'));
      await letSettle(tester);
    }
    await shoot(tester, 'intro_welcome_again_3');
  });

  testWidgets('sign in', (tester) async {
    await pumpScreen(tester, const SignInScreen(), as: null);
    await shoot(tester, 'intro_sign_in');
    await pumpScreen(tester, const SignInScreen(), as: null, dark: true);
    await shoot(tester, 'intro_sign_in_dark');
  });

  testWidgets('road moves', (tester) async {
    await openIntro(tester, sawWelcome: true);
    for (final ms in [300, 350, 400, 500]) {
      await tester.pump(Duration(milliseconds: ms));
    }
    await shoot(tester, 'intro_road_1', scale: 1.4);
    for (final i in [2, 3, 4]) {
      await tester.pump(const Duration(milliseconds: 260));
      await shoot(tester, 'intro_road_$i', scale: 1.4);
    }
    await letSettle(tester);
    await tester.tap(find.text('Explorer  Ishaan', findRichText: true));
    await tester.pump();
    await tester.pump();
    for (final i in [5, 6, 7, 8]) {
      await tester.pump(const Duration(milliseconds: 110));
      await shoot(tester, 'intro_road_$i', scale: 1.4);
    }
    await letSettle(tester);
  });

  testWidgets('small sign in', (tester) async {
    await pumpScreen(
      tester,
      const SignInScreen(),
      as: null,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'intro_small_road');
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -900));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_road_end');
    await tester.tap(find.text('Use my mobile number'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_number');
    await tester.enterText(find.byType(TextField), '123');
    await tester.tap(find.text('Get a code'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_number_wrong');
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.tap(find.text('Get a code'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_code');
    await tester.enterText(find.byType(TextField), '2580');
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_name');
  });

  testWidgets('phone', (tester) async {
    await pumpScreen(tester, const SignInScreen(), as: null);
    await tester.tap(find.text('Use my mobile number'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    await shoot(tester, 'intro_phone_turn');
    await letSettle(tester, 1);
    tester.view.viewInsets = const FakeViewPadding(bottom: 672);
    await letSettle(tester, 1);
    await tester.enterText(find.byType(TextField), '98765 4');
    await letSettle(tester, 1);
    await shoot(tester, 'intro_phone_number');
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.tap(find.text('Get a code'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_phone_code');
    await tester.enterText(find.byType(TextField), '25');
    await letSettle(tester, 1);
    await shoot(tester, 'intro_phone_code_half');
    await tester.enterText(find.byType(TextField), '2581');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shoot(tester, 'intro_phone_code_wrong');
    await letSettle(tester, 1);
    await tester.enterText(find.byType(TextField), '2580');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));
    await shoot(tester, 'intro_phone_code_right');
    await letSettle(tester, 2);
    await tester.enterText(find.byType(TextField).first, 'Farida Khan');
    await letSettle(tester, 1);
    await shoot(tester, 'intro_phone_name');
  });

  testWidgets('quiz', (tester) async {
    await pumpScreen(tester, const MatchQuizScreen(), as: 'u-ishaan');
    await shoot(tester, 'intro_quiz_1');
    await tester.tap(find.text('Up to five days'));
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_2');
    await tester.tap(find.text('Next'));
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_3');
    await tester.tap(find.text('Snow'));
    await letSettle(tester);
    await tester.tap(find.text('Lakes'));
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_3_picked');
    await tester.tap(find.text('Next'));
    await letSettle(tester);
    await tester.tap(find.text('A walk now and then'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, 'intro_quiz_4');
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_5');
    await tester.tap(find.text('The north'));
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_6');
    await tester.tap(find.text('In the plains'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Show my treks'));
    await tester.pump();
    for (final i in [1, 2, 3]) {
      await tester.pump(const Duration(milliseconds: 420));
      await shoot(tester, 'intro_quiz_reveal_$i', scale: 1.4);
    }
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_7');
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -560));
    await letSettle(tester);
    await shoot(tester, 'intro_quiz_7_more');
  });

  testWidgets('dark quiz', (tester) async {
    await pumpScreen(tester, const MatchQuizScreen(), as: 'u-ananya', dark: true);
    await shoot(tester, 'intro_quiz_dark_1');
    for (final answer in ['A week', 'Next', 'Next', 'I trek for days at a time', 'The south']) {
      await tester.tap(find.text(answer));
      await letSettle(tester);
    }
    await shoot(tester, 'intro_quiz_dark_6');
    await tester.tap(find.text(asWritten('Above 3,500 m')));
    await letSettle(tester);
    await tester.tap(find.text('Show my treks'));
    await letSettle(tester, 4);
    await shoot(tester, 'intro_quiz_dark_7');
    for (final i in [1, 2]) {
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -560));
      await letSettle(tester);
      await shoot(tester, 'intro_quiz_dark_7_more$i');
    }
  });

  testWidgets('explorer waiting for an answer', (tester) async {
    final read = await pumpScreen(
      tester,
      const ExplorerHomeScreen(),
      as: 'u-ishaan',
      tab: Routes.home,
    );
    read.read(approvalsProvider.notifier).applyForRole(role: Role.leader);
    await letSettle(tester);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -420));
    await letSettle(tester);
    await shoot(tester, 'intro_home_waiting');
  });

  testWidgets('lands', (tester) async {
    const answers = [
      (1, <Wish>{}, null, null, false),
      (4, <Wish>{Wish.forest}, Legs.strong, null, false),
      (7, <Wish>{}, null, null, false),
      (10, <Wish>{Wish.culture}, Legs.still, null, false),
      (12, <Wish>{Wish.forts}, Legs.trekked, null, false),
      (2, <Wish>{Wish.sea}, null, null, false),
      (11, <Wish>{}, Legs.walks, Home.south, false),
      (11, <Wish>{Wish.forest}, Legs.walks, Home.east, true),
      (5, <Wish>{Wish.forts, Wish.lakes}, Legs.trekked, null, false),
      (11, <Wish>{Wish.forts, Wish.culture}, Legs.walks, null, true),
      (8, <Wish>{Wish.sea, Wish.culture}, Legs.walks, null, true),
      (1, <Wish>{Wish.snow, Wish.culture, Wish.lakes}, Legs.trekked, null, true),
    ];
    for (final (i, (month, wishes, legs, home, camp)) in answers.indexed) {
      await pumpScreen(
        tester,
        Builder(
          builder: (_) {
            final scene = landFor(month: month, wishes: wishes, legs: legs, home: home, camp: camp);
            return QuizLand(
              scene: scene,
              hour: const [6.4, 9.5, 9.5, 13.0, 16.2, 13.0, 18.2, 20.6, 13.0, 20.6, 20.6, 20.6][i],
              closeness: closenessFor(const [1, 2, 5, 7, 9][i % 5], scene.land),
              walked: .4,
            );
          },
        ),
        as: null,
        size: const Size(390, 363),
      );
      await shoot(tester, 'intro_land_$i', scale: 1.2);
    }
  });

  testWidgets('small match', (tester) async {
    await pumpScreen(
      tester,
      const MatchQuizScreen(),
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
      dark: true,
    );
    await shoot(tester, 'intro_small_quiz_1');
    await tester.ensureVisible(find.text('One day'));
    await tester.tap(find.text('One day'));
    await letSettle(tester);
    await tester.ensureVisible(find.text('Jul'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Jul'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_quiz_2');
    await tester.tap(find.text('Next'));
    await letSettle(tester, 1);
    await tester.ensureVisible(find.text('The sea'));
    await letSettle(tester, 1);
    await tester.tap(find.text('The sea'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_quiz_3');
    await tester.tap(find.text('Next'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_quiz_4');
    await tester.tap(find.text('Next'));
    await letSettle(tester, 1);
    await tester.ensureVisible(find.text('The south'));
    await letSettle(tester, 1);
    await tester.tap(find.text('The south'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_quiz_6');
    await tester.tap(find.text('Show my treks'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_quiz_7');
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -420));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_small_quiz_8');
  });

  testWidgets('explorer home', (tester) async {
    for (final dark in [false, true]) {
      final tail = dark ? '_dark' : '';
      await pumpScreen(
        tester,
        const ExplorerHomeScreen(),
        as: 'u-ishaan',
        tab: Routes.home,
        dark: dark,
        now: dark ? DateTime(2027, 1, 9, 18, 10) : null,
      );
      await letSettle(tester);
      await shoot(tester, 'intro_home$tail');
      for (final i in [1, 2]) {
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -560));
        await letSettle(tester);
        await shoot(tester, 'intro_home${tail}_$i');
      }
    }
  });

  testWidgets('small explorer home', (tester) async {
    await pumpScreen(
      tester,
      const ExplorerHomeScreen(),
      as: 'u-ishaan',
      tab: Routes.home,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'intro_home_small_0');
    for (final i in [1, 2, 3, 4]) {
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -420));
      await letSettle(tester, 1);
      await shoot(tester, 'intro_home_small_$i');
    }
  });

  testWidgets('trail ready', (tester) async {
    await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
    await shoot(tester, 'intro_ready');
    await tester.tap(find.text('Add your mobile number'));
    await letSettle(tester);
    await shoot(tester, 'intro_ready_about');
    await tester.ensureVisible(find.text('Save'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Save'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_ready_about_wrong');
    await tester.enterText(find.byType(TextFormField).at(1), '9876543210');
    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    await letSettle(tester, 1);
    await tester.tapAt(tester.getCenter(slider));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_ready_about_end');
    await tester.ensureVisible(find.text('Save'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Save'));
    await tester.pump();
    for (final i in [1, 2, 3, 4, 5, 6]) {
      await tester.pump(const Duration(milliseconds: 220));
      await shoot(tester, 'intro_ready_stroke_$i', scale: 1.4);
    }
    await letSettle(tester);
    await tester.tap(find.text('Add someone to call'));
    await letSettle(tester);
    await shoot(tester, 'intro_ready_contact');
    await tester.enterText(find.byType(TextFormField).first, 'Leela Rao');
    await tester.tap(find.text('Mother'));
    await tester.enterText(find.byType(TextFormField).last, '9876500000');
    await tester.pump();
    await tester.ensureVisible(find.text('Save'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Save'));
    await letSettle(tester);
    await shoot(tester, 'intro_ready_two');
    await tester.tap(find.text('Answer about your health'));
    await letSettle(tester);
    await tester.tap(find.text('Something my leader should know'));
    await tester.tap(find.text('B+'));
    await letSettle(tester);
    await shoot(tester, 'intro_ready_health');
    await tester.tap(find.text('Nothing to declare'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Save'));
    await letSettle(tester);
    await tester.tap(find.text('Make the trail promise'));
    await letSettle(tester);
    await tester.tap(find.text('Aadhaar'));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_ready_promise');
    await tester.drag(find.text('Slide to promise'), const Offset(320, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, 'intro_ready_promised');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 1000));
    await shoot(tester, 'intro_ready_last');
    await letSettle(tester);
    await shoot(tester, 'intro_ready_done');
  });

  testWidgets('dark trail ready', (tester) async {
    await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan', dark: true);
    await shoot(tester, 'intro_ready_dark');
    await tester.tap(find.text('ID and a promise'));
    await letSettle(tester);
    await shoot(tester, 'intro_ready_dark_promise');
    await pumpScreen(tester, const TrailReadyScreen(), as: 'u-stanzin', dark: true);
    await shoot(tester, 'intro_ready_dark_leader');
    await tester.tap(find.text('About you'));
    await letSettle(tester);
    await shoot(tester, 'intro_ready_dark_about');
  });

  testWidgets('small trail ready', (tester) async {
    await pumpScreen(
      tester,
      const TrailReadyScreen(),
      as: 'u-ishaan',
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'intro_ready_small_0');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -500));
    await letSettle(tester, 1);
    await shoot(tester, 'intro_ready_small_1');
    for (final (i, step) in const [
      'About you',
      'Someone to call',
      'Your health',
      'ID and a promise',
    ].indexed) {
      final row = find.text(step);
      await tester.ensureVisible(row);
      await letSettle(tester, 1);
      await tester.tap(row);
      await letSettle(tester, 1);
      await shoot(tester, 'intro_ready_small_sheet_$i');
      await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -900));
      await letSettle(tester, 1);
      await shoot(tester, 'intro_ready_small_sheet_${i}_end');
      Navigator.of(tester.element(find.byType(SingleChildScrollView).last)).pop();
      await letSettle(tester, 1);
    }
  });
}
