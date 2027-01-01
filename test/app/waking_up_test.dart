import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';

import '../support/hand.dart';
import '../support/whole_app.dart';

void main() {
  setUpAll(loadFonts);

  test('asked for again, the clock is a new one', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    var told = 0;
    container.listen(clockProvider, (_, _) => told++);
    container.invalidate(clockProvider);
    container.read(clockProvider);
    expect(told, 1);
  });

  testWidgets('a page left open overnight knows the next morning what day it is', (tester) async {
    var now = testNow;
    final hand = await Hand.open(tester, as: 'u-ananya', clock: () => now);
    final trip = hand.read(nextTripProvider)!;
    final days = trip.daysToGo(now);
    await hand.sees('$days days to Brahmatal');
    now = now.add(const Duration(days: 1));
    await hand.wakePhone();
    await hand.sees('${days - 1} days to Brahmatal');
    expect(hand.app.at, Routes.home);
    expect(hand.read(nextTripProvider)!.booking.id, trip.booking.id);
    await hand.putDown();
  });
}
