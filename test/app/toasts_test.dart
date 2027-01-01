import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/seed/people.dart';

import '../support/hand.dart';
import '../support/whole_app.dart';

// A toast stays up for a while, and people do not wait for it to go.
void main() {
  setUpAll(loadFonts);

  testWidgets('the button of a toast still works when its page has gone', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.tap('Explore');
    await hand.tap('Brahmatal, Garhwal');
    await hand.tap('Compare with another trek');
    await hand.back();
    await hand.tap(RegExp('^You(,|\$)'));
    await hand.tap('Explore', under: 'Pick one more trek to compare with Brahmatal.');
    expect(hand.app.at, Routes.explore);

    await hand.tap('Kuari Pass, Garhwal');
    await hand.tap('Compare with another trek');
    await hand.back();
    await hand.tap('Compare');
    expect(hand.app.at, Routes.compare('brahmatal', 'kuari-pass'));
    await hand.back();
    expect(hand.app.at, Routes.explore);
    await hand.putDown();
  });
}
