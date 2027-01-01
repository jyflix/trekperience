import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' show ClientException;
import 'package:http/testing.dart';
import 'package:trekperience/app/app.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/router.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/common/open_route.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/app.dart';

/// The whole app, signed in as [userId] or not at all.
Future<(ProviderContainer, GoRouter)> startApp(WidgetTester tester, {String? userId}) async {
  usePhone(tester);
  muteSensors();
  Haptics.enabled = false;
  final container = ProviderContainer(
    overrides: [
      jsonStoreProvider.overrideWithValue(MemoryJsonStore()),
      clockProvider.overrideWithValue(() => testNow),
      httpClientProvider.overrideWithValue(
        MockClient((_) async => throw ClientException('No internet in tests')),
      ),
      positionSourceProvider.overrideWithValue(const NoGps()),
    ],
  );
  addTearDown(container.dispose);
  if (userId != null) container.read(sessionProvider.notifier).signInAs(userId);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const TrekperienceApp()),
  );
  await tester.pump(const Duration(milliseconds: 100));
  return (container, container.read(routerProvider));
}

String where(GoRouter router) => router.state.uri.toString();

Future<void> go(WidgetTester tester, GoRouter router, String path) async {
  router.go(path);
  await letSettle(tester, 1);
}

String accountOf(Role role) => switch (role) {
  Role.explorer => DemoAccounts.explorer,
  Role.member => DemoAccounts.member,
  Role.leader => DemoAccounts.leader,
  Role.organiser => DemoAccounts.organiser,
  Role.admin => DemoAccounts.admin,
};

void main() {
  for (final role in Role.values) {
    testWidgets('${role.label}: own tabs open, others lead somewhere sensible', (tester) async {
      final (_, router) = await startApp(tester, userId: accountOf(role));
      final own = Tabs.of(role);
      for (final tab in Tabs.all) {
        await go(tester, router, tab.path);
        final open = {Routes.explore, Routes.learn, Routes.campfire};
        final expected = own.contains(tab)
            ? tab.path
            : open.contains(tab.path) || (tab == Tabs.trail && role == Role.leader)
            ? Routes.visit(tab.path)
            : Routes.home;
        expect(where(router), expected, reason: '${role.name} opens ${tab.path}');
        expect(tester.takeException(), isNull, reason: tab.path);
      }
    });
  }

  testWidgets('a visited tab has a way back to home', (tester) async {
    final (_, router) = await startApp(tester, userId: DemoAccounts.member);
    await go(tester, router, Routes.home);
    router.go(Routes.learn);
    await letSettle(tester, 1);
    expect(where(router), Routes.visit(Routes.learn));
    expect(router.canPop(), isTrue);
    await tester.tap(find.bySemanticsLabel('Back').hitTestable().first);
    await letSettle(tester, 1);
    expect(where(router), Routes.home);
    expect(find.byType(RidgeBar), findsOneWidget);
  });

  testWidgets('a path known only at run time switches tabs or opens on top', (tester) async {
    final (_, router) = await startApp(tester, userId: DemoAccounts.leader);
    await go(tester, router, Routes.home);
    final context = tester.element(find.byType(RidgeBar));
    openRoute(context, Routes.roster);
    await letSettle(tester, 1);
    expect(where(router), Routes.roster);
    expect(router.canPop(), isFalse);
    openRoute(context, Routes.campfire);
    await letSettle(tester, 1);
    expect(router.canPop(), isTrue);
    router.pop();
    await letSettle(tester, 1);
    expect(where(router), Routes.roster);
  });

  testWidgets('a desk stays shut for whoever does not sit at it', (tester) async {
    final (container, router) = await startApp(tester, userId: DemoAccounts.member);
    for (final path in [
      Routes.scan,
      Routes.newBatch,
      Routes.studio,
      Routes.payouts,
      Routes.controls,
      Routes.audit,
      Routes.person(DemoAccounts.leader),
    ]) {
      await go(tester, router, path);
      expect(where(router), Routes.home, reason: path);
    }
    container.read(sessionProvider.notifier).signInAs(DemoAccounts.admin);
    await letSettle(tester, 1);
    await go(tester, router, Routes.audit);
    expect(where(router), Routes.audit);
  });

  testWidgets('signed out: help is open, the rest waits at the door', (tester) async {
    final (container, router) = await startApp(tester);
    await go(tester, router, Routes.explore);
    expect(where(router), Routes.welcome);
    container.read(sessionProvider.notifier).finishWelcome();
    await go(tester, router, Routes.explore);
    expect(where(router), Routes.signIn);
    for (final path in [Routes.helplines, Routes.lantern, Routes.compass]) {
      await go(tester, router, path);
      expect(where(router), path);
    }
    expect(tester.takeException(), isNull);
  });
}
