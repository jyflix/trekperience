import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/pass_ticket.dart';
import 'package:trekperience/features/sky/night_strip.dart';

import '../support/film.dart';
import '../support/whole_app.dart';

// Films the moments of the moving picture in the README, to build/film/.
// Needs ffmpeg. One of them: flutter test test/shots/film_shot.dart --name pass

Future<Film> _camera(WidgetTester tester, String name) => Film.start(tester, name, fps: 20);

Future<WholeApp> _open(
  WidgetTester tester,
  Role role,
  String path, {
  DateTime? at,
  bool dark = false,
  int wait = 2,
}) async {
  final app = await WholeApp.start(
    tester,
    as: accountOf(role),
    clock: at == null ? null : () => at,
    dark: dark,
  );
  await app.go(path, wait);
  return app;
}

void main() {
  setUpAll(loadFonts);

  // The first phone: finding a trek.

  testWidgets('opening', (tester) async {
    await WholeApp.start(tester);
    final film = await _camera(tester, 'opening');
    await film.roll(2600);
    await film.drag(const Offset(330, 420), const Offset(-280, 0), milliseconds: 450);
    await film.roll(1100);
    await film.end();
  });

  testWidgets('map', (tester) async {
    await _open(tester, Role.member, Routes.explore);
    final film = await _camera(tester, 'map');
    await film.roll(300);
    await film.tap(find.text('Map'));
    await film.roll(2500);
    await film.end();
  });

  testWidgets('trek', (tester) async {
    await _open(tester, Role.member, Routes.explore);
    final film = await _camera(tester, 'trek');
    await film.roll(300);
    await film.tap(find.bySemanticsLabel(RegExp('^Brahmatal,')).first);
    await film.roll(1100);
    await film.drag(const Offset(20, 235), const Offset(362, 0), milliseconds: 3000);
    await film.roll(500);
    await film.end();
  });

  // The second: going on it.

  testWidgets('packing', (tester) async {
    final app = await _open(tester, Role.member, Routes.packing('brahmatal'));
    final packing = app.container.read(packingProvider('brahmatal').notifier);
    final packed = app.container.read(packingProvider('brahmatal')).packed;
    final essentials = [
      for (final gear in app.container.read(packingListProvider('brahmatal')))
        if (gear.essential && !packed.contains(gear.id)) gear.id,
    ];
    for (final id in essentials.take(essentials.length - 3)) {
      packing.toggle(id);
    }
    await letSettle(tester, 3);
    final film = await _camera(tester, 'packing');
    await film.roll(300);
    for (final id in essentials.skip(essentials.length - 3)) {
      packing.toggle(id);
      await film.roll(500);
    }
    await film.roll(1400);
    await film.end();
  });

  testWidgets('pass', (tester) async {
    final app = await _open(tester, Role.member, Routes.pass('bk-6'));
    final ticket = tester.getCenter(find.byType(PassTicket));
    final film = await _camera(tester, 'pass');
    await film.roll(300);
    await film.drag(ticket + const Offset(120, 0), const Offset(-240, 0), milliseconds: 700);
    await film.roll(900);
    _checkIn(app.container, 'bk-6');
    await film.roll(2200);
    await film.end();
  });

  testWidgets('walk', (tester) async {
    final app = await _open(tester, Role.member, Routes.trail);
    await app.container.read(liveTrekProvider.notifier).start('kedarkantha', simulated: true);
    await letSettle(tester, 4);
    final film = await _camera(tester, 'walk');
    await film.roll(3200);
    await film.end();
    app.container.read(liveTrekProvider.notifier).discard();
    await letSettle(tester);
  });

  testWidgets('stamp', (tester) async {
    final app = await _open(tester, Role.member, Routes.you);
    app.router.go(Routes.passport);
    await tester.pump();
    final film = await _camera(tester, 'stamp');
    await film.roll(3600);
    await film.end();
  });

  // The third: everybody else, and the evening.

  testWidgets('arrival', (tester) async {
    final app = await _open(tester, Role.member, Routes.you);
    final me = accountOf(Role.member);
    app.container
        .read(usersProvider.notifier)
        .patch(me, (user) => user.copyWith(role: Role.leader));
    final film = await _camera(tester, 'arrival');
    await film.roll(3400);
    await film.end();
  });

  testWidgets('approve', (tester) async {
    await _open(tester, Role.admin, Routes.approvals);
    final paper = tester.getCenter(find.byType(ListView).last);
    final film = await _camera(tester, 'approve');
    await film.roll(300);
    await film.drag(paper, const Offset(190, 0), milliseconds: 600);
    await film.roll(500);
    await film.tap(find.text('Make them a trek leader'));
    await film.roll(2200);
    await film.end();
  });

  testWidgets('fire', (tester) async {
    await _open(tester, Role.member, Routes.campfire);
    final film = await _camera(tester, 'fire');
    await film.roll(500);
    await film.drag(const Offset(300, 420), const Offset(0, 300), milliseconds: 1100);
    await film.roll(1500);
    await film.end();
  });

  testWidgets('sky', (tester) async {
    await _open(
      tester,
      Role.member,
      Routes.sky('kedarkantha'),
      at: DateTime(2027, 1, 9, 19, 45),
      wait: 3,
    );
    for (final (label, seconds) in [('What is up', 2), (RegExp('^Dhruva'), 3), ('Close', 2)]) {
      await tester.tap(find.bySemanticsLabel(label));
      await letSettle(tester, seconds);
    }
    final strip = tester.getRect(find.byType(NightStrip));
    final film = await _camera(tester, 'sky');
    await film.roll(200);
    await film.drag(
      strip.centerLeft + Offset(strip.width * .12, -10),
      Offset(strip.width * .78, 0),
      milliseconds: 3000,
    );
    await film.roll(500);
    await film.end();
  });
}

void _checkIn(ProviderContainer container, String bookingId) {
  final session = container.read(sessionProvider.notifier)..signInAs(accountOf(Role.leader));
  for (final person in container.read(bookingByIdProvider(bookingId))!.people) {
    container.read(bookingsProvider.notifier).checkIn(bookingId, person.id);
  }
  session.signInAs(accountOf(Role.member));
}
