import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' show ClientException;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/data/weather/weather_provider.dart';

import 'shot.dart';

export 'shot.dart';

/// A winter Saturday morning, when most tests take place.
final testNow = DateTime(2027, 1, 9, 7, 40);

/// Every path the screen under test asked to open, oldest first.
final pushed = <String>[];

/// Shows one screen the way the app would: signed in, themed, on a phone, with
/// the seeded demo world behind it. Anything it navigates to lands in [pushed].
///
/// Pass [tab] (a tab's path) for a screen that lives under the ridge bar.
/// There is no internet unless [overrides] bring it, so weather shows the
/// seasonal estimate, and no GPS unless there is a [gps]. Never follow with `pumpAndSettle`: the scenery
/// never stops moving.
Future<ProviderContainer> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  String? as = 'u-ananya',
  DateTime? now,
  bool dark = false,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool still = false,
  String? tab,
  PositionSource gps = const NoGps(),
  List<Override> overrides = const [],
}) async {
  usePhone(tester, size: size);
  final ratio = tester.view.devicePixelRatio;
  final edges = FakeViewPadding(top: 47 * ratio, bottom: 34 * ratio);
  tester.view
    ..padding = edges
    ..viewPadding = edges;
  muteSensors();
  Haptics.enabled = false;
  pushed.clear();

  final at = now ?? testNow;
  final container = ProviderContainer(
    overrides: [
      jsonStoreProvider.overrideWithValue(MemoryJsonStore()),
      clockProvider.overrideWithValue(() => at),
      httpClientProvider.overrideWithValue(
        MockClient((_) async => throw ClientException('No internet in tests')),
      ),
      positionSourceProvider.overrideWithValue(gps),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  if (as != null) container.read(sessionProvider.notifier).signInAs(as);

  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => tab == null ? screen : _UnderRidge(tab: tab, child: screen),
      ),
      GoRoute(
        path: '/:rest(.*)',
        builder: (_, state) {
          final to = state.uri.toString();
          if (pushed.isEmpty || pushed.last != to) pushed.add(to);
          return Scaffold(body: Center(child: Text(to)));
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: TrailTheme.day,
        darkTheme: TrailTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: Duration.zero,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: still),
          child: child!,
        ),
      ),
    ),
  );
  await letSettle(tester);
  return container;
}

/// Lets entrances, charts and futures finish. Use it where you would reach for
/// `pumpAndSettle`.
Future<void> letSettle(WidgetTester tester, [int seconds = 2]) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A phone whose owner said no to location.
class NoGps implements PositionSource {
  const NoGps();

  @override
  Future<GpsTrouble?> prepare({bool toRecord = false}) async => GpsTrouble.denied;

  @override
  Stream<Fix> watch({required String title, required String text}) => const Stream.empty();

  @override
  Future<Fix?> current({bool ask = false}) async => null;

  @override
  Stream<Fix> look() => const Stream.empty();

  @override
  Future<void> openSettings(GpsTrouble trouble) async {}
}

/// A tab's screen with the real navigation bar under it.
class _UnderRidge extends ConsumerWidget {
  const _UnderRidge({required this.tab, required this.child});

  final String tab;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = Tabs.of(ref.watch(roleProvider));
    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: RidgeBar(
        tabs: tabs,
        index: tabs.indexWhere((t) => t.path == tab).clamp(0, tabs.length - 1),
        onTap: (i) => context.go(tabs[i].path),
      ),
    );
  }
}
