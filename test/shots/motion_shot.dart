import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/scene_hero.dart';
import 'package:trekperience/common/stone_rail.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/motion/pages.dart';
import 'package:trekperience/core/motion/travel.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/ui/scene_header.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/app.dart';

/// Movements that only exist between two screens, caught halfway.
void main() {
  setUpAll(loadFonts);

  testWidgets('a card grows into its page and back', (tester) async {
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
    container.read(sessionProvider.notifier).signInAs('u-ananya');
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const _Rail()),
        GoRoute(
          path: '/trek/:id',
          pageBuilder: (_, state) =>
              AscendPage(key: state.pageKey, child: _Page(state.pathParameters['id']!)),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: TrailTheme.day, routerConfig: router),
      ),
    );
    await letSettle(tester);
    await tester.tap(find.byType(TrekStone).first);
    await tester.pump();
    await tester.pump();
    for (final (i, ms) in [80, 90, 110, 140, 400].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'flight_$i');
    }
    await letSettle(tester, 1);
    await shoot(tester, 'flight_5');
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await shoot(tester, 'flight_back');
    await letSettle(tester, 1);
  });

  testWidgets('pulling brings up the sun, waiting leaves footprints', (tester) async {
    await pumpScreen(
      tester,
      TabPage(
        title: 'Pull me',
        onRefresh: () => Future<void>.delayed(const Duration(milliseconds: 1500)),
        children: const [
          SizedBox(height: 40),
          Center(child: TrailLoader(label: 'Asking the mountain')),
        ],
      ),
    );
    final drag = await tester.startGesture(const Offset(195, 300));
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, 14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'pull_half');
    for (var i = 0; i < 20; i++) {
      await drag.moveBy(const Offset(0, 16));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'pull_full');
    await drag.up();
    await letSettle(tester, 1);
    await shoot(tester, 'pull_wait');
    await letSettle(tester, 2);
  });
}

class _Rail extends ConsumerWidget {
  const _Rail();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Center(child: StoneRail(treks: ref.watch(liveTreksProvider))),
  );
}

class _Page extends ConsumerWidget {
  const _Page(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trek trek = ref.watch(trekByIdProvider(id))!;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SceneHeader(
            scene: trek.scene,
            title: trek.name,
            kicker: Text(trek.devanagari),
            wrapScene: (child) => SceneHero.page(trekId: id, scene: trek.scene, child: child),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 800)),
        ],
      ),
    );
  }
}
