import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' show ClientException;
import 'package:http/testing.dart';
import 'package:trekperience/app/app.dart';
import 'package:trekperience/app/router.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';

import 'app.dart';
import 'reminders.dart';

export 'app.dart';

/// The whole app with its real router, as opposed to the single screen that
/// [pumpScreen] shows.
class WholeApp {
  WholeApp._(this.tester, this.container, this.board);

  final WidgetTester tester;
  final ProviderContainer container;

  /// The reminders that are waiting on this phone.
  final PaperBoard board;

  GoRouter get router => container.read(routerProvider);

  /// The path on top.
  String get at => router.state.uri.toString();

  static Future<WholeApp> start(
    WidgetTester tester, {
    String? as,
    DateTime Function()? clock,
    bool dark = false,
    bool still = false,
    double textScale = 1,
    Size size = const Size(390, 844),
    JsonStore? storage,
    PositionSource gps = const NoGps(),
    List<Override> overrides = const [],
  }) async {
    usePhone(tester, size: size);
    final ratio = tester.view.devicePixelRatio;
    final edges = FakeViewPadding(top: 47 * ratio, bottom: 34 * ratio);
    tester.view
      ..padding = edges
      ..viewPadding = edges;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    muteSensors();
    _muteLauncher();
    Haptics.enabled = false;

    final board = PaperBoard();
    final container = ProviderContainer(
      overrides: [
        jsonStoreProvider.overrideWithValue(storage ?? MemoryJsonStore()),
        clockProvider.overrideWith((ref) {
          final tell = clock ?? () => testNow;
          return () => tell();
        }),
        httpClientProvider.overrideWithValue(
          MockClient((_) async => throw ClientException('No internet in tests')),
        ),
        positionSourceProvider.overrideWithValue(gps),
        reminderBoardProvider.overrideWithValue(board),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);
    container
        .read(settingsProvider.notifier)
        .change(
          (s) =>
              s.copyWith(themeMode: dark ? 'dark' : 'light', reduceMotion: still, haptics: false),
        );
    if (as != null) container.read(sessionProvider.notifier).signInAs(as);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TrekperienceApp()),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return WholeApp._(tester, container, board);
  }

  Future<void> go(String path, [int seconds = 1]) async {
    router.go(path);
    await letSettle(tester, seconds);
  }

  void signInAs(String userId) => container.read(sessionProvider.notifier).signInAs(userId);

  /// Switches the reminders on, as somebody does in the settings.
  Future<void> remind() async {
    await container.read(reminderSwitchProvider)(true);
    await letSettle(tester, 1);
  }
}

/// A home screen that takes icon shortcuts and does nothing with them.
void _muteLauncher() =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/quick_actions'),
      (_) async => null,
    );

String accountOf(Role role) => switch (role) {
  Role.explorer => DemoAccounts.explorer,
  Role.member => DemoAccounts.member,
  Role.leader => DemoAccounts.leader,
  Role.organiser => DemoAccounts.organiser,
  Role.admin => DemoAccounts.admin,
};
