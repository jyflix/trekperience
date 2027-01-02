import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_actions/quick_actions.dart';
// The plugin's own base class is the only way to stand in for a launcher.
// ignore: depend_on_referenced_packages
import 'package:quick_actions_platform_interface/platform_interface/quick_actions_platform.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/domain/role.dart';

import '../support/whole_app.dart';

void main() {
  late _Launcher launcher;
  setUp(() => QuickActionsPlatform.instance = launcher = _Launcher());

  group('a long press on the icon', () {
    for (final (role, titles) in [
      (Role.explorer, ['SOS', 'Find a trek', 'Helplines']),
      (Role.member, ['SOS', 'Boarding pass', 'Track a walk', 'Helplines']),
      (Role.leader, ['SOS', 'Scan a pass', 'Track a walk', 'Helplines']),
      (Role.organiser, ['SOS', 'Bookings', 'Helplines']),
      (Role.admin, ['SOS', 'Safety desk', 'Helplines']),
    ]) {
      testWidgets('offers the ${role.label.toLowerCase()} what they need', (tester) async {
        await WholeApp.start(tester, as: accountOf(role));
        expect([for (final item in launcher.items) item.localizedTitle], titles);
      });
    }

    testWidgets('offers only the helplines when nobody is signed in', (tester) async {
      await WholeApp.start(tester);
      expect(launcher.items.single.type, Routes.helplines);
    });

    testWidgets('changes with whoever takes the phone', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.member));
      app.signInAs(accountOf(Role.admin));
      await letSettle(tester, 1);
      expect([for (final item in launcher.items) item.localizedTitle], contains('Safety desk'));
    });

    testWidgets('starts the app on SOS, with home underneath', (tester) async {
      launcher.startedWith = Routes.sos;
      final app = await WholeApp.start(tester, as: accountOf(Role.member));
      await letSettle(tester, 1);
      expect(app.at, Routes.sos);
      // Nor does the splash, when its time is up, take it away again.
      await letSettle(tester, 4);
      expect(app.at, Routes.sos);
      app.router.pop();
      await letSettle(tester, 1);
      expect(app.at, Routes.home);
    });

    for (final still in [false, true]) {
      testWidgets('opens SOS however late the phone says so, still: $still', (tester) async {
        for (var late = 100; late <= 2100; late += 200) {
          launcher
            ..startedWith = Routes.sos
            ..takes = Duration(milliseconds: late);
          final app = await WholeApp.start(tester, as: accountOf(Role.member), still: still);
          await letSettle(tester, 4);
          expect(app.at, Routes.sos, reason: 'after $late ms');
          app.router.pop();
          await letSettle(tester, 1);
          expect(app.at, Routes.home, reason: 'underneath, after $late ms');
          await tester.pumpWidget(const SizedBox());
          await letSettle(tester, 1);
        }
      });
    }

    testWidgets('opens a tab as a tab, and never the same page twice', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(Role.member));
      await app.go(Routes.home);
      launcher.tap(Routes.trail);
      await letSettle(tester, 1);
      expect(app.at, Routes.trail);
      launcher.tap(Routes.sos);
      await letSettle(tester, 1);
      launcher.tap(Routes.sos);
      await letSettle(tester, 1);
      app.router.pop();
      await letSettle(tester, 1);
      expect(app.at, Routes.trail);
    });

    testWidgets('gives the helplines to someone who is signed out', (tester) async {
      launcher.startedWith = Routes.helplines;
      final app = await WholeApp.start(tester);
      await letSettle(tester, 1);
      expect(app.at, Routes.helplines);
    });
  });

  testWidgets('a reminder goes up when asked for, and opens the boarding pass', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    await app.go(Routes.home);
    expect(app.board.up, isEmpty);

    await app.container.read(reminderSwitchProvider)(true);
    await letSettle(tester, 1);
    final trip = app.container.read(nextTripProvider)!;
    app.board.tap(app.board.up.first);
    await letSettle(tester, 1);
    expect(app.at, Routes.pass(trip.booking.id));
  });
}

/// The phone's home screen.
class _Launcher extends QuickActionsPlatform {
  List<ShortcutItem> items = const [];

  /// The shortcut that started the app, if one did, and how long the phone
  /// takes to say so.
  String? startedWith;
  Duration takes = Duration.zero;
  ValueChanged<String>? _onTap;

  void tap(String type) => _onTap!(type);

  @override
  Future<void> initialize(QuickActionHandler handler) async {
    _onTap = handler;
    if (startedWith case final type?) {
      await Future<void>.delayed(takes);
      // Android's plugin tells it twice.
      handler(type);
      handler(type);
    }
  }

  @override
  Future<void> setShortcutItems(List<ShortcutItem> items) async => this.items = items;
}
