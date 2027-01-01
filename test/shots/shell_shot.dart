import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/common/role_scene.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/ui/scene_header.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/role.dart';

import '../support/whole_app.dart';

// Run with: flutter test test/shots/shell_shot.dart
// What lies around the screens: the scene header and the ridge bar, a walk that
// goes on meanwhile, another account, another role.

void main() {
  setUpAll(loadFonts);
  setUp(muteSensors);

  Widget screen(ThemeData theme, Role role, int tab, double hour) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Scaffold(
      extendBody: true,
      bottomNavigationBar: RidgeBar(
        tabs: Tabs.of(role),
        index: tab,
        onTap: (_) {},
        badges: const {'/you': 3},
      ),
      body: CustomScrollView(
        slivers: [
          SceneHeader(
            scene: role.scene,
            hour: hour,
            title: 'Good morning, Ananya',
            kicker: const Text('Friday, 1 January'),
            detail: 'Kedarkantha in 8 days',
            actions: [
              RoundAction(
                icon: Icons.search_rounded,
                label: 'Search',
                onScene: true,
                onPressed: () {},
              ),
              RoundAction(
                icon: Icons.notifications_none_rounded,
                label: 'Notices',
                badge: 2,
                onScene: true,
                onPressed: () {},
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.list(
              children: [
                for (var i = 0; i < 9; i++) ...[
                  SectionTitle('Section ${i + 1}', action: 'See all', onAction: () {}),
                  const Panel(child: SizedBox(height: 60, width: double.infinity)),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );

  testWidgets('roles at different hours', (tester) async {
    usePhone(tester);
    tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
    for (final (i, (role, hour, dark)) in [
      (Role.explorer, 6.4, false),
      (Role.member, 10.0, false),
      (Role.leader, 17.6, false),
      (Role.admin, 21.0, true),
    ].indexed) {
      await tester.pumpWidget(screen(dark ? TrailTheme.dark : TrailTheme.day, role, i, hour));
      await tester.pump(const Duration(seconds: 1));
      await shoot(tester, 'shell_${role.name}', scale: 1);
    }
  });

  testWidgets('scrolled, and between tabs', (tester) async {
    usePhone(tester);
    tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
    await tester.pumpWidget(screen(TrailTheme.day, Role.member, 0, 10));
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -150));
    await tester.pumpWidget(screen(TrailTheme.day, Role.member, 3, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await shoot(tester, 'shell_half', scale: 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump(const Duration(seconds: 1));
    await shoot(tester, 'shell_closed', scale: 1);
  });

  testWidgets('a new role is announced', (tester) async {
    final WholeApp(:container, :router) = await WholeApp.start(tester, as: 'u-ananya');
    router.go(Routes.home);
    await letSettle(tester);
    await shoot(tester, 'shell_home');

    container.read(sessionProvider.notifier).signInAs('u-kabir');
    await letSettle(tester);
    await shoot(tester, 'shell_other_account');
    container.read(usersProvider.notifier).setRole('u-ananya', Role.leader);
    container.read(sessionProvider.notifier).signInAs('u-ananya');
    await letSettle(tester);
    await shoot(tester, 'shell_new_role');
  });

  testWidgets('explorer becomes a member', (tester) async {
    final WholeApp(:container, :router) = await WholeApp.start(tester, as: 'u-ishaan');
    router.go(Routes.home);
    await letSettle(tester);
    // What finishing the four steps does.
    container.read(usersProvider.notifier).patch('u-ishaan', (u) => u.copyWith(role: Role.member));
    for (final (i, ms) in [350, 500, 700, 1200].indexed) {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shoot(tester, 'shell_arrival_$i');
    }
  });

  testWidgets('a walk stays in sight on other tabs', (tester) async {
    final WholeApp(:container, :router) = await WholeApp.start(tester, as: 'u-ananya');
    router.go(Routes.home);
    await letSettle(tester);
    final live = container.read(liveTrekProvider.notifier);
    await live.start(container.read(liveTreksProvider).first.id, simulated: true);
    await letSettle(tester, 4);
    await shoot(tester, 'shell_strip_walking');
    live.pause();
    await letSettle(tester, 1);
    await shoot(tester, 'shell_strip_paused');
    router.go(Routes.trail);
    await letSettle(tester, 1);
    await shoot(tester, 'shell_strip_hidden');
    live.discard();
    await letSettle(tester, 1);
  });

  testWidgets('switch account', (tester) async {
    final WholeApp(:router) = await WholeApp.start(tester, as: 'u-ananya');
    router.go(Routes.home);
    await letSettle(tester);
    await tester.longPress(find.descendant(of: find.byType(RidgeBar), matching: find.text('You')));
    await letSettle(tester, 1);
    await shoot(tester, 'shell_switcher');
  });
}
