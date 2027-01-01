import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/theme/palette.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/whole_app.dart';

/// The strip over the tab bar that leads back to what is still going on.
void main() {
  setUpAll(loadFonts);

  final sos = find.text('SOS open since 7:40 am');

  Color plank(WidgetTester tester, Finder words) =>
      (tester
                  .widget<Container>(
                    find.ancestor(of: words, matching: find.byType(Container)).first,
                  )
                  .decoration!
              as BoxDecoration)
          .color!;

  testWidgets('an open SOS stays in sight on every tab but its own', (tester) async {
    final app = await WholeApp.start(tester, as: DemoAccounts.member);
    await app.go(Routes.home);
    expect(sos, findsNothing);

    app.container.read(incidentsProvider.notifier).raise(kind: IncidentKind.sos);
    for (final tab in [Routes.home, Routes.explore, Routes.campfire, Routes.you]) {
      await app.go(tab);
      expect(sos.hitTestable(), findsOneWidget, reason: tab);
      expect(plank(tester, sos), Palette.sos);
    }
    await app.go(Routes.trail);
    expect(sos.hitTestable(), findsNothing);

    await app.go(Routes.campfire);
    await tester.tap(sos);
    await letSettle(tester, 1);
    expect(app.at, Routes.sos);
    app.router.pop();
    await letSettle(tester, 1);
    expect(app.at, Routes.campfire);

    final mine = app.container.read(mySosProvider)!;
    app.container.read(incidentsProvider.notifier).markSafe(mine.id);
    await letSettle(tester);
    expect(sos.hitTestable(), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a simulated walk says so, and an SOS goes before it', (tester) async {
    final app = await WholeApp.start(tester, as: DemoAccounts.member);
    final live = app.container.read(liveTrekProvider.notifier);
    await live.start('triund', simulated: true);
    await app.go(Routes.home);
    final walk = find.text('Simulated, Triund');
    expect(walk.hitTestable(), findsOneWidget);

    final said = find.semantics.byLabel('Back to your simulated walk on Triund');
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(said, findsOne);
    semantics.dispose();

    app.container.read(incidentsProvider.notifier).raise(kind: IncidentKind.sos);
    await letSettle(tester, 1);
    expect(sos.hitTestable(), findsOneWidget);
    expect(walk.hitTestable(), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
