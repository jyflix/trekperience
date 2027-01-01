import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/role_arrival.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/milestone.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/role.dart';

import '../support/whole_app.dart';

void main() {
  final ananya = accountOf(Role.member), admin = accountOf(Role.admin);

  /// Hands the phone over the way the screens do.
  Future<void> handTo(WholeApp app, String userId) async {
    app.signInAs(userId);
    app.router.go(Routes.home);
    await letSettle(app.tester, 1);
  }

  void promote(WholeApp app, Role role) =>
      app.container.read(usersProvider.notifier).setRole(ananya, role);

  testWidgets('who became something while away is told once, when they are back', (tester) async {
    final app = await WholeApp.start(tester, as: ananya);
    await app.go(Routes.home);
    await handTo(app, admin);
    expect(app.at, Routes.home);
    promote(app, Role.leader);
    await letSettle(tester, 1);
    expect(app.at, Routes.home);

    await handTo(app, ananya);
    expect(app.at, Routes.roleArrival);
    await letSettle(tester, 3);
    expect(find.text('Ananya, you are a trek leader now'), findsOne);
    await tester.tap(find.text('Start'));
    await letSettle(tester, 1);
    expect(app.at, Routes.home);

    await handTo(app, admin);
    await handTo(app, ananya);
    expect(app.at, Routes.home);
  });

  testWidgets('who was never here before is told nothing', (tester) async {
    final app = await WholeApp.start(tester, as: admin);
    await app.go(Routes.home);
    promote(app, Role.leader);
    await handTo(app, ananya);
    expect(app.at, Routes.home);
  });

  testWidgets('a restart keeps what has been seen, and what has not', (tester) async {
    final storage = MemoryJsonStore();
    var app = await WholeApp.start(tester, as: ananya, storage: storage);
    await app.go(Routes.home);
    await handTo(app, admin);
    promote(app, Role.leader);
    await letSettle(tester, 1);

    await tester.pumpWidget(const SizedBox());
    app = await WholeApp.start(tester, storage: storage);
    await app.go(Routes.home);
    await handTo(app, ananya);
    expect(app.at, Routes.roleArrival);

    await tester.pumpWidget(const SizedBox());
    app = await WholeApp.start(tester, storage: storage);
    await letSettle(tester, 4);
    expect(app.at, Routes.home);
    expect(app.container.read(seenRolesProvider)[ananya], Role.leader);
  });

  testWidgets('when the app closed in between, home comes first', (tester) async {
    final storage = MemoryJsonStore({'seen-roles': '{"$ananya": "explorer", "gone": "king"}'});
    final app = await WholeApp.start(tester, as: ananya, storage: storage);
    await letSettle(tester, 4);
    expect(app.at, Routes.roleArrival);
    app.router.pop();
    await letSettle(tester, 1);
    expect(app.at, Routes.home);
  });

  testWidgets('with less motion everything stands there at once, and stays', (tester) async {
    final app = await WholeApp.start(tester, as: ananya, still: true);
    await app.go(Routes.home);
    app.router.go(Routes.roleArrival);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final button = find.text('Start');
    expect(button.hitTestable(), findsOne);
    final there = tester.getCenter(button);
    await letSettle(tester, 3);
    expect(tester.getCenter(button), there);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('large letters leave room to read what happened before both buttons', (tester) async {
    await pumpScreen(
      tester,
      const RoleArrivalScreen(trekId: 'double-decker-root-bridge'),
      as: ananya,
      size: const Size(320, 640),
      textScale: 2,
      still: true,
    );
    await letSettle(tester, 1);
    expect(tester.getRect(find.byType(RoadStone)).top, greaterThanOrEqualTo(0));
    final said = tester.getRect(find.text('Ananya, you are a member now'));
    expect(said.bottom, lessThan(640 - 34));
    expect(said.bottom, lessThan(tester.getRect(find.text('Book Double Decker Root Bridge')).top));
    await tester.ensureVisible(find.text('Not now'));
    await letSettle(tester, 1);
    expect(find.text('Not now').hitTestable(), findsOne);
  });
}
