import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/before_walk.dart';
import 'package:trekperience/features/trail/flag_planting.dart';
import 'package:trekperience/features/trail/recap_screen.dart';
import 'package:trekperience/features/trail/trail_plan.dart';
import 'package:trekperience/features/trail/walking_view.dart';

import '../support/whole_app.dart';

/// The ways into a walk and out of it, with everything around it that can
/// change meanwhile.
void main() {
  setUpAll(loadFonts);

  Future<void> walkToTheEnd(WidgetTester tester, WholeApp app) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^Pause')).first);
    await letSettle(tester, 1);
    final finger = await tester.startGesture(tester.getCenter(find.text('Hold to finish')));
    await letSettle(tester);
    await finger.up();
    await letSettle(tester, 1);
    await tester.tap(find.text('Jump to the end'));
    await letSettle(tester, 5);
    expect(app.at, startsWith('/recap/'));
  }

  testWidgets('the flag comes down, whichever way somebody leaves the story', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    await app.go(Routes.trail);
    await app.container.read(liveTrekProvider.notifier).start('kedarkantha', simulated: true);
    await letSettle(tester);
    await walkToTheEnd(tester, app);

    // The way a toast's button or a reminder goes.
    await app.go(Routes.campfire);
    await app.go(Routes.trail, 2);
    expect(find.byType(FlagPlanting), findsNothing);
    expect(find.byType(BeforeWalk), findsOneWidget);

    // And the way most people go: back.
    await app.container.read(liveTrekProvider.notifier).start('kedarkantha', simulated: true);
    await letSettle(tester);
    expect(find.byType(WalkingView), findsOneWidget);
    await walkToTheEnd(tester, app);
    app.router.pop();
    await letSettle(tester);
    expect(find.byType(BeforeWalk), findsOneWidget);
  });

  testWidgets('a walk can be ended by somebody who became an organiser on it', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    final me = app.container.read(currentUserProvider)!.id;
    await app.container.read(liveTrekProvider.notifier).start('kedarkantha', simulated: true);
    app.signInAs(accountOf(Role.admin));
    app.container.read(usersProvider.notifier).setRole(me, Role.organiser);
    app.signInAs(me);
    await letSettle(tester, 3);
    await tester.tap(find.text('Start'));
    await letSettle(tester);
    final strip = find.bySemanticsLabel(RegExp('^Back to your simulated walk'));
    await tester.tap(strip);
    await letSettle(tester);
    expect(find.byType(WalkingView), findsOneWidget);
    await walkToTheEnd(tester, app);
    expect(app.container.read(liveTrekProvider).isOn, isFalse);
    expect(app.container.read(myLogsProvider).where((log) => log.simulated), hasLength(1));
    expect(find.byType(RecapScreen), findsOneWidget);

    app.router.pop();
    await letSettle(tester);
    expect(app.at, Routes.home);
    // Over now, so the page is shut again.
    await app.go(Routes.visit(Routes.trail), 2);
    expect(app.at, Routes.home);
  });

  testWidgets('a paused account ends its walk and keeps its tabs', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    final me = app.container.read(currentUserProvider)!.id;
    await app.go(Routes.trail);
    await app.container.read(liveTrekProvider.notifier).start('kedarkantha', simulated: true);
    app.signInAs(accountOf(Role.admin));
    app.container.read(usersProvider.notifier).setSuspended(me, true);
    app.signInAs(me);
    await app.go(Routes.trail, 2);
    await walkToTheEnd(tester, app);
    app.router.pop();
    await letSettle(tester);
    expect(app.at, Routes.trail);
    expect(find.byType(BeforeWalk), findsOneWidget);
  });

  testWidgets('a trek picked by hand never stands between somebody and their trip', (tester) async {
    var now = testNow;
    final app = await WholeApp.start(tester, as: accountOf(Role.member), clock: () => now);
    TrailOffer offer() => app.container.read(trailOfferProvider)!;
    void choose(String id) => app.container.read(chosenTrekProvider.notifier).choose(id);

    final trip = app.container.read(nextTripProvider)!;
    expect(offer().batch?.id, trip.batch.id);
    choose(trip.trek.id);
    expect(offer().batch?.id, trip.batch.id, reason: 'picked by hand it is still the trip');

    choose('kalsubai');
    await app.go(Routes.trail, 2);
    expect(offer().batch, isNull);
    await tester.tap(find.text('Back to your trek'));
    await letSettle(tester, 1);
    expect(offer().batch?.id, trip.batch.id);
    expect(find.text('Back to your trek'), findsNothing);

    choose('kalsubai');
    app.signInAs(accountOf(Role.leader));
    await letSettle(tester, 1);
    expect(app.container.read(chosenTrekProvider), isNull);

    app.signInAs(accountOf(Role.member));
    choose('kalsubai');
    await letSettle(tester, 1);
    now = trip.batch.start.add(const Duration(hours: 6));
    app.container.invalidate(todayProvider);
    await letSettle(tester, 1);
    expect(offer().trek.id, trip.trek.id);
    expect(offer().dayNumber, 1);
  });
}
