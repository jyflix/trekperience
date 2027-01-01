import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/every_page.dart';
import '../support/whole_app.dart';

/// Opens every page as somebody who has only just found the app. Every other
/// role has a file of its own beside this one, so that they run side by side,
/// and so have unusual accounts (every_page_first_day, every_page_paused).
void main() {
  // Or every letter is a wide square, and text that fits on a phone does not
  // fit here.
  setUpAll(loadFonts);

  testEveryPage(Role.explorer);

  for (final look in looks) {
    testWidgets('Signed out, ${look.name}', (tester) async {
      final app = await startLooking(tester, look);
      await walkPages(app, [
        Routes.welcome,
        Routes.helplines,
        Routes.lantern,
        Routes.compass,
        Routes.sky(),
      ]);
      await walkPages(app, const [Routes.signIn]);
    });
  }
}
