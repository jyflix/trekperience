import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/longest_walk.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/store/users.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('the longest walk is asked for where it is missed, and kept', (tester) async {
    final app = await pumpScreen(
      tester,
      as: 'u-ishaan',
      Scaffold(
        body: Builder(
          builder: (context) => SunButton(label: 'Ask', onPressed: () => askLongestWalk(context)),
        ),
      ),
    );
    app
        .read(usersProvider.notifier)
        .updateMe((me) => me.copyWith(fitness: me.fitness.copyWith(longestWalkKm: 0)));
    await tester.tap(find.text('Ask'));
    await letSettle(tester);
    expect(find.text('Your longest walk in one day'), findsOneWidget);

    final semantics = tester.ensureSemantics();
    expect(
      tester.semantics.find(find.byType(Slider)),
      isSemantics(label: 'Longest walk in one day', value: '10 kilometres'),
    );
    semantics.dispose();

    await tester.drag(find.byType(Slider), const Offset(500, 0));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await letSettle(tester);
    expect(find.text('Your longest walk in one day'), findsNothing);
    expect(app.read(currentUserProvider)!.fitness.longestWalkKm, 50);
  });
}
