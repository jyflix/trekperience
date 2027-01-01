import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/app.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/router.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/common/weather_glyph.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/data/weather/weather.dart';
import 'package:trekperience/domain/role.dart';

import '../support/app.dart';

/// The whole app, as it starts on a phone.
Future<(ProviderContainer, GoRouter)> _open(WidgetTester tester, {String? as}) async {
  usePhone(tester);
  tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
  muteSensors();
  Haptics.enabled = false;
  final container = ProviderContainer(
    overrides: [
      jsonStoreProvider.overrideWithValue(MemoryJsonStore()),
      clockProvider.overrideWithValue(() => testNow),
    ],
  );
  addTearDown(container.dispose);
  if (as != null) container.read(sessionProvider.notifier).signInAs(as);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const TrekperienceApp()),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return (container, container.read(routerProvider));
}

void main() {
  setUpAll(loadFonts);

  testWidgets('a new role is announced', (tester) async {
    final (container, router) = await _open(tester, as: 'u-ananya');
    router.go(Routes.home);
    await letSettle(tester);
    await shoot(tester, 'app_member');

    container.read(sessionProvider.notifier).signInAs('u-kabir');
    await letSettle(tester);
    await shoot(tester, 'app_admin');
    container.read(usersProvider.notifier).setRole('u-ananya', Role.leader);
    container.read(sessionProvider.notifier).signInAs('u-ananya');
    await letSettle(tester);
    await shoot(tester, 'app_after_promotion');
  });

  testWidgets('explorer becomes a member', (tester) async {
    final (container, router) = await _open(tester, as: 'u-ishaan');
    router.go(Routes.home);
    await letSettle(tester);
    // What finishing the four steps does.
    container.read(usersProvider.notifier).patch('u-ishaan', (u) => u.copyWith(role: Role.member));
    for (final (i, ms) in [350, 500, 700, 1200].indexed) {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shoot(tester, 'arrival_$i');
    }
  });

  testWidgets('a walk stays in sight on other tabs', (tester) async {
    final (container, router) = await _open(tester, as: 'u-ananya');
    router.go(Routes.home);
    await letSettle(tester);
    final live = container.read(liveTrekProvider.notifier);
    await live.start(container.read(liveTreksProvider).first.id, simulated: true);
    await letSettle(tester, 4);
    await shoot(tester, 'strip_walking');
    live.pause();
    await letSettle(tester, 1);
    await shoot(tester, 'strip_paused');
    router.go(Routes.trail);
    await letSettle(tester, 1);
    await shoot(tester, 'strip_hidden');
    live.discard();
    await letSettle(tester, 1);
  });

  testWidgets('weather glyphs', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Center(
          child: Wrap(
            spacing: 24,
            runSpacing: 24,
            children: [
              for (final kind in WeatherKind.values)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [WeatherGlyph(kind, size: 64), Text(kind.label)],
                ),
              const WeatherGlyph(WeatherKind.clear, size: 64, night: true),
              const WeatherGlyph(WeatherKind.partly, size: 64, night: true),
            ],
          ),
        ),
      ),
    );
    await shoot(tester, 'glyphs');
  });

  testWidgets('switch account', (tester) async {
    final (_, router) = await _open(tester, as: 'u-ananya');
    router.go(Routes.home);
    await letSettle(tester);
    await tester.longPress(find.descendant(of: find.byType(RidgeBar), matching: find.text('You')));
    await letSettle(tester, 1);
    await shoot(tester, 'switcher');
  });

  testWidgets('scene grows into the page', (tester) async {
    final container = await pumpScreen(tester, const _Rail());
    expect(container.read(liveTreksProvider), isNotEmpty);
    await shoot(tester, 'flight_0');
    await tester.tap(find.byType(TrekStone).first);
    await tester.pump();
    expect(pushed, isNotEmpty);
  });
}

class _Rail extends ConsumerWidget {
  const _Rail();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Center(child: StoneRail(treks: ref.watch(liveTreksProvider))),
  );
}
