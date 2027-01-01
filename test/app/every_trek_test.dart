import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/features/booking/booking_flow_screen.dart';
import 'package:trekperience/features/prepare/packing_screen.dart';
import 'package:trekperience/features/prepare/permits_screen.dart';
import 'package:trekperience/features/trek/route_map_screen.dart';
import 'package:trekperience/features/trek/trek_detail_screen.dart';
import 'package:trekperience/features/trek/weather_screen.dart';

import '../support/app.dart';
import '../support/reading.dart';

/// The pages that are filled from the catalogue, for every trek in it: names of
/// one word and of four, one day and nine, no reviews and a dozen, open and closed.
/// On the smallest phone, with the largest letters.
void main() {
  setUpAll(loadFonts);

  for (final trek in catalogTreks) {
    testWidgets(trek.name, (tester) async {
      for (final (name, page) in [
        ('trek', TrekDetailScreen(trekId: trek.id)),
        ('weather', WeatherScreen(trekId: trek.id)),
        ('packing', PackingScreen(trekId: trek.id)),
        ('permits', PermitsScreen(trekId: trek.id)),
        ('dates', BookingFlowScreen(trekId: trek.id)),
      ]) {
        await pumpScreen(tester, _AllAtOnce(page), size: _paper, textScale: 2, still: true);
        expect(tester.takeException(), isNull, reason: name);
        expect(splitWords(tester), isEmpty, reason: '$name: words broken in two');
      }
      await pumpScreen(
        tester,
        RouteMapScreen(trekId: trek.id),
        size: _phone,
        textScale: 2,
        still: true,
      );
      expect(tester.takeException(), isNull, reason: 'route');
      expect(splitWords(tester), isEmpty, reason: 'route: words broken in two');
    });
  }
}

const _phone = Size(320, 640);

/// As narrow as a phone and so long that a whole page lies on it.
const _paper = Size(320, 14000);

/// Lays a page out from top to bottom without scrolling, and lets it believe
/// that it is on a phone.
class _AllAtOnce extends StatelessWidget {
  const _AllAtOnce(this.page);

  final Widget page;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(size: _phone),
    child: page,
  );
}
