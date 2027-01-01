import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/live/sea_level.dart';

void main() {
  test('knows how far the sea lies under the ellipsoid', () {
    // Out of a grid six times as fine.
    for (final (place, lat, lng, metres) in const [
      ('Triund', 32.2572, 76.3525, 40.1),
      ('Leh', 34.15, 77.58, 23.7),
      ('Kedarkantha', 31.02, 78.17, 34.2),
      ('Valley of Flowers', 30.70, 79.616, 18.8),
      ('Delhi', 28.61, 77.21, 52.6),
      ('Goechala', 27.57, 88.19, 32.1),
      ('Shillong', 25.57, 91.88, 48.0),
      ('Gokarna', 14.55, 74.32, 85.3),
      ('Port Blair', 11.62, 92.73, 61.7),
      ('Kanyakumari', 8.08, 77.55, 98.6),
    ]) {
      expect(SeaLevel.under(lat, lng), closeTo(metres, 3), reason: place);
    }
  });

  test('has an answer for every trek, and none far from India', () {
    for (final trek in catalogTreks) {
      for (final spot in [trek.base, trek.high]) {
        expect(SeaLevel.under(spot.lat, spot.lng), inInclusiveRange(15, 106), reason: spot.name);
      }
    }
    expect(SeaLevel.under(51.5, 0), 0);
    expect(SeaLevel.under(38.2, 77), 0);
    expect(SeaLevel.under(20, 98.1), 0);
  });

  test('changes gently, so that nobody climbs by walking on', () {
    for (var lat = 6.1; lat < 37.9; lat += .613) {
      for (var lng = 68.1; lng < 97.9; lng += .487) {
        // Some 300 m further on.
        expect(
          (SeaLevel.under(lat + .002, lng + .002) - SeaLevel.under(lat, lng)).abs(),
          lessThan(.25),
          reason: '$lat, $lng',
        );
      }
    }
  });
}
