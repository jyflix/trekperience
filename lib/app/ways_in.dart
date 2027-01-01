import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_actions/quick_actions.dart';

import '../data/reminders/reminder_board.dart';
import '../data/reminders/reminders.dart';
import '../data/store/bookings.dart';
import '../data/store/users.dart';
import '../domain/role.dart';
import 'router.dart';
import 'routes.dart';
import 'tabs.dart';

/// What a long press on the app's icon offers whoever is signed in. The
/// shortcut's type is the route it opens.
///
/// Phones show four at most and put the first one nearest to the finger, so
/// SOS always comes first.
final iconShortcutsProvider = Provider<List<ShortcutItem>>((ref) {
  final role = ref.watch(currentUserProvider.select((user) => user?.role));
  final pass = ref.watch(nextTripProvider.select((trip) => trip?.booking.id));

  ShortcutItem shortcut(String route, String title, String picture) =>
      ShortcutItem(type: route, localizedTitle: title, icon: 'ic_shortcut_$picture');

  return [
    if (role != null) shortcut(Routes.sos, 'SOS', 'sos'),
    ...switch (role) {
      null => const [],
      Role.explorer => [shortcut(Routes.explore, 'Find a trek', 'walk')],
      Role.member => [
        if (pass != null) shortcut(Routes.pass(pass), 'Boarding pass', 'ticket'),
        shortcut(Routes.trail, 'Track a walk', 'walk'),
      ],
      Role.leader => [
        shortcut(Routes.scan, 'Scan a pass', 'scan'),
        shortcut(Routes.trail, 'Track a walk', 'walk'),
      ],
      Role.organiser => [shortcut(Routes.desk, 'Bookings', 'ticket')],
      Role.admin => [shortcut(Routes.safety, 'Safety desk', 'shield')],
    },
    shortcut(Routes.helplines, 'Helplines', 'phone'),
  ];
});

/// The ways into the app that start outside it: a long press on its icon, and a
/// reminder on the lock screen. Keeps both up to date for as long as the app
/// runs.
class WaysIn {
  WaysIn(this._ref);

  final WidgetRef _ref;

  Future<void> open() async {
    await _quietly(() => const QuickActions().initialize(_go));
    await _ref.read(reminderBoardProvider).open(_go);
    if (!_ref.context.mounted) return;
    _ref
      ..listenManual(iconShortcutsProvider, (was, now) {
        if (!listEquals(_types(was), _types(now))) {
          _quietly(() => const QuickActions().setShortcutItems(now));
        }
      }, fireImmediately: true)
      ..listenManual(remindersProvider, (was, now) {
        if (!listEquals(was, now)) _ref.read(reminderBoardProvider).put(now);
      }, fireImmediately: true);
  }

  static List<String>? _types(List<ShortcutItem>? items) =>
      items?.map((item) => item.type).toList();

  /// Goes to [route] with home underneath, so that back does not leave the app.
  Future<void> _go(String route) async {
    // The app may only just have been started, with nothing on screen yet.
    await WidgetsBinding.instance.endOfFrame;
    if (!_ref.context.mounted) return;
    final router = _ref.read(routerProvider);
    final user = _ref.read(currentUserProvider);

    if (router.state.uri.path == Routes.splash) {
      router.go(user == null ? Routes.welcome : Routes.home);
      await WidgetsBinding.instance.endOfFrame;
      if (!_ref.context.mounted) return;
    }
    if (router.state.uri.toString() == route) return;
    final isTab = user != null && Tabs.of(user.role).any((tab) => tab.path == route);
    isTab ? router.go(route) : router.push(route);
  }

  /// Not every launcher has shortcuts, and neither does a browser.
  static Future<void> _quietly(Future<void> Function() work) async {
    try {
      await work();
    } on Object catch (error) {
      debugPrint('Icon shortcuts: $error');
    }
  }
}
