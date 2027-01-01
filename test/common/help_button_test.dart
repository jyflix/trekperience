import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/help_button.dart';
import 'package:trekperience/features/admin/admin_overview_screen.dart';
import 'package:trekperience/features/discover/home_screen.dart';
import 'package:trekperience/features/intro/explorer_home_screen.dart';
import 'package:trekperience/features/leader/leader_today_screen.dart';
import 'package:trekperience/features/organiser/organiser_home_screen.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  for (final (who, home) in const <(String, Widget)>[
    ('u-ishaan', ExplorerHomeScreen()),
    ('u-ananya', HomeScreen()),
    ('u-stanzin', LeaderTodayScreen()),
    ('u-meera', OrganiserHomeScreen()),
    ('u-kabir', AdminOverviewScreen()),
  ]) {
    testWidgets('a number that answers is one tap from the home of $who', (tester) async {
      await pumpScreen(tester, home, as: who, tab: Routes.home);
      await tester.tap(find.byType(HelpButton));
      await letSettle(tester, 1);
      expect(pushed, [Routes.helplines]);
    });
  }
}
