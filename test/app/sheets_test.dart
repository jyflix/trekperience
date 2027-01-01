import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/whole_app.dart';

// A tab has a navigator of its own, below the tab bar. What opens there is cut
// off by the bar, which pictures of a single screen do not show.

void main() {
  setUpAll(loadFonts);

  for (final (role, path, open, last) in [
    (Role.admin, Routes.approvals, 'Approve', 'Not yet'),
    (Role.member, Routes.explore, 'Filters', RegExp('^Show ')),
    (Role.leader, Routes.incidents, 'Raise an incident', null),
  ]) {
    testWidgets('a sheet on ${role.label} $path covers the tab bar', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(role));
      await app.go(path, 2);
      final bar = find.byType(RidgeBar).hitTestable();
      expect(bar, findsOne);
      await tester.ensureVisible(find.text(open).first);
      await tester.tap(find.text(open).first);
      await letSettle(tester, 1);
      expect(bar, findsNothing);
      if (last != null) expect(find.textContaining(last).hitTestable(), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
