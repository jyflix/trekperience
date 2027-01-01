import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/features/discover/roadside.dart';

void main() {
  Roadside road(double width) => Roadside(width: width, signHeight: 216);

  test('no stone fills a tablet, and none gets too small for its name', () {
    for (var width = 320.0; width <= 1400; width += 2) {
      final stone = road(width).stoneWidth;
      expect(stone, inInclusiveRange(133, 240), reason: '$width');
    }
    expect(road(390).abreast, 2);
    expect(road(820).abreast, 4);
    expect(road(1194).abreast, 4);
  });

  test('narrow stones grow taller, and more so with large letters', () {
    expect(road(390).stoneHeight, closeTo(252, .01));
    final small = Roadside(width: 320, signHeight: 216, letters: 1.6);
    expect(small.stoneHeight, 236);
  });

  test('the road is centred, and stones and signpost keep out of each other', () {
    for (final width in const [320.0, 390.0, 600.0, 820.0, 1194.0]) {
      final it = road(width);
      final places = [it.sign, for (var n = 0; n < 16; n++) it.stone(n)];
      for (final (i, a) in places.indexed) {
        expect(places.skip(i + 1).any(a.overlaps), isFalse, reason: '$width, $i');
      }
      final left = it.stone(0).left, right = it.stone(it.abreast - 1).right;
      expect(left, closeTo(width - right, .01), reason: '$width');
      expect(it.length(5), greaterThanOrEqualTo(it.stone(4).bottom));
      expect(it.length(5), greaterThanOrEqualTo(it.stone(3).bottom));
    }
  });

  test('every stone in view is built, whatever the height of the signpost', () {
    for (final width in const [320.0, 390.0, 820.0, 1194.0]) {
      for (final sign in const [200.0, 340.0]) {
        final it = Roadside(width: width, signHeight: sign, letters: 1.2);
        for (var offset = 0.0; offset < 2000; offset += 37) {
          for (var n = 0; n < 29; n++) {
            final place = it.stone(n);
            if (place.bottom <= offset || place.top >= offset + 600) continue;
            expect(n, inInclusiveRange(it.firstAt(offset), it.lastAt(offset + 600)));
          }
        }
      }
    }
  });
}
