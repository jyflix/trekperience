import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/stars_data.dart';
import 'package:trekperience/domain/sky/bodies.dart';
import 'package:trekperience/domain/sky/pointing.dart';
import 'package:trekperience/domain/sky/sights.dart';
import 'package:trekperience/domain/sky/sky_moment.dart';
import 'package:trekperience/domain/sky/star_map.dart';
import 'package:trekperience/domain/sky/turn.dart';
import 'package:trekperience/domain/sky/whats_up.dart';
import 'package:trekperience/domain/sky/words.dart';

import 'sky_reference.dart';

const camps = <String, Camp>{
  'leh': (lat: 34.1526, lng: 77.5771),
  'lohajung': (lat: 30.1, lng: 79.6),
  'munnar': (lat: 10.0889, lng: 77.0595),
};

final map = StarMap.unpack(
  stars: packedStars,
  places: starPlaces,
  milkyWay: packedMilkyWay,
  along: milkyWayAlong,
  across: milkyWayAcross,
  reach: milkyWayReach,
);

void main() {
  group('against astropy', () {
    for (final (place, clock, body, altitude, azimuth, lit) in skyReference) {
      test('$body from $place, $clock', () {
        final sky = SkyMoment(camps[place]!, DateTime.parse('$clock:00'));
        final way = switch (body) {
          'sun' => sky.sun,
          'moon' => sky.moon,
          'polaris' => sky.stars(map.way(11767)),
          'sirius' => sky.stars(map.way(32349)),
          'canopus' => sky.stars(map.way(30438)),
          _ => sky.planet(Planet.values.byName(body)),
        };
        final off = degrees(way.angleTo(wayTowards(radians(azimuth), radians(altitude))));
        expect(off, lessThan(body == 'moon' ? .15 : .1));
        if (lit != null) expect(sky.lit, closeTo(lit, .01));
      });
    }
  });

  group('the map', () {
    test('every star of every sight is in it', () {
      for (final sight in Sights.all) {
        for (final star in sight.all) {
          expect(map.way(star).length, closeTo(1, 1e-3), reason: '${sight.name} $star');
        }
      }
    });

    test('the brightest come first, and Sirius is the first', () {
      expect(map.placeOf(32349), 0);
      for (var i = 1; i < map.magnitudes.length; i++) {
        expect(map.magnitudes[i], greaterThanOrEqualTo(map.magnitudes[i - 1]));
      }
    });
  });

  group('the night', () {
    final camp = camps['lohajung']!;

    test('by day it is the coming one, opened when it is dark', () {
      final night = SkyNight.around(camp, DateTime(2027, 1, 9, 10));
      expect(night.sunset.day, 9);
      expect(night.sunset.hour, 17);
      expect(night.opening.minute % 5, 0);
      expect(night.opening.isBefore(night.dark), isFalse);
      expect(night.opening.difference(night.dark).inMinutes, lessThan(5));
      expect(night.holds(DateTime(2027, 1, 9, 10)), isFalse);
    });

    test('after midnight it is still the one that began the evening before', () {
      final night = SkyNight.around(camp, DateTime(2027, 1, 10, 3));
      expect(night.sunset.day, 9);
      expect(night.sunrise.day, 10);
      expect(night.holds(DateTime(2027, 1, 10, 3)), isTrue);
    });

    test('its two ends are 0 and 1, and a time finds its way back', () {
      final night = SkyNight.of(camp, DateTime(2027, 6, 1));
      expect(night.at(0), night.sunset);
      expect(night.share(night.sunrise), 1);
      expect(night.share(night.at(.37)), closeTo(.37, 1e-4));
      expect(night.dark.isBefore(night.grey), isTrue);
    });
  });

  group('in words', () {
    test('where a thing stands', () {
      expect(whereWords(wayTowards(radians(135), radians(45))), 'In the south-east, halfway up');
      expect(whereWords(wayTowards(radians(180), radians(20))), 'Low in the south');
      expect(whereWords(wayTowards(radians(350), radians(80))), 'Almost overhead');
      expect(whereWords(wayTowards(0, radians(-5))), 'Below the horizon');
      expect(directionOf(radians(359)), 'north');
      expect(fistsUp(radians(31)), 3);
    });

    test('which way to turn the phone', () {
      final south = wayTowards(radians(180), radians(30));
      String? to(double azimuth, double altitude) =>
          turnWords(south, wayTowards(radians(azimuth), radians(altitude)));
      expect(to(185, 32), isNull);
      expect(to(240, 30), 'Turn right');
      expect(to(120, 60), 'Turn left and look higher');
      expect(to(180, 5), 'Look lower');
      expect(to(355, 30), 'Turn round');
      expect(to(20, 85), 'Look higher');
    });
  });

  group('what is up', () {
    final guide = SkyGuide(map);
    Set<String> up(String place, DateTime at) => {
      for (final s in guide.up(SkyMoment(camps[place]!, at))) s.sight.id,
    };

    test('Mriga rules a January evening, Vrishchika a July one', () {
      final january = guide.up(SkyMoment(camps['lohajung']!, DateTime(2027, 1, 9, 20)));
      expect(january.first.sight.id, 'mriga');
      expect(directionOf(january.first.way.azimuth), 'south-east');
      final july = up('lohajung', DateTime(2027, 7, 5, 22));
      expect(july, contains('vrishchika'));
      expect(july, isNot(contains('mriga')));
    });

    test('nothing is named that the ridge or the daylight hides', () {
      for (var hour = 0; hour < 24; hour++) {
        final sky = SkyMoment(camps['leh']!, DateTime(2027, 3, 4, hour));
        for (final (sight: _, :way) in guide.up(sky)) {
          expect(degrees(way.altitude), greaterThan(SkyGuide.clearOfRidge - .01));
        }
      }
      expect(up('leh', DateTime(2027, 3, 4, 12)).difference({'moon'}), isEmpty);
    });

    test('Trishanku shows in Kerala and never in Ladakh', () {
      final late = DateTime(2027, 4, 20, 23);
      expect(up('munnar', late), contains('trishanku'));
      for (var hour = 0; hour < 24; hour++) {
        expect(up('leh', DateTime(2027, 4, 20, hour)), isNot(contains('trishanku')));
      }
    });

    test('a full Moon takes Akash Ganga away and says so', () {
      final camp = camps['lohajung']!;
      final full = DateTime(2027, 9, 15, 23);
      final sky = SkyMoment(camp, full);
      expect(sky.lit, greaterThan(.97));
      expect(up('lohajung', full), isNot(contains('milky-way')));
      expect(
        guide.moonWords(sky, SkyNight.around(camp, full), (_) => 'T'),
        contains('drown the fainter stars'),
      );
      expect(up('lohajung', DateTime(2027, 9, 2, 20, 30)), contains('milky-way'));
    });

    test('what comes later comes in order and is really up then', () {
      final camp = camps['lohajung']!;
      final now = DateTime(2027, 1, 9, 19);
      final night = SkyNight.around(camp, now);
      final sky = SkyMoment(camp, now);
      final later = guide.later(sky, night);
      expect(later, isNotEmpty);
      final now0 = {for (final s in guide.up(sky)) s.sight.id};
      for (final (i, coming) in later.indexed) {
        expect(now0, isNot(contains(coming.sight.id)));
        if (i > 0) expect(coming.at.isBefore(later[i - 1].at), isFalse);
        final then = SkyMoment(camp, coming.at.add(const Duration(minutes: 10)));
        expect(guide.canSee(coming.sight, guide.wayTo(coming.sight, then), then), isTrue);
      }
    });
  });

  group('pointing', () {
    // The field in India: north, and down into the ground.
    final field = wayTowards(0, radians(-40)) * 45;
    const up = (x: 0.0, y: 0.0, z: 9.81);

    /// What the sensors feel in a phone whose axes lie along these ways.
    (Way, Way) feel(Way right, Way top, Way glass) {
      final held = Turn(right, top, glass);
      return (held(up), held(field));
    }

    const east = (x: 1.0, y: 0.0, z: 0.0);
    const north = (x: 0.0, y: 1.0, z: 0.0);
    const sky = (x: 0.0, y: 0.0, z: 1.0);

    void looks(Way right, Way top, Way glass, Way ahead) {
      final (push, pull) = feel(right, top, glass);
      final held = heldBy(push: push, field: pull)!;
      expect(aheadOf(held).angleTo(ahead), lessThan(1e-6));
      expect(held((x: 0, y: 1, z: 0)).angleTo(top), lessThan(1e-6));
    }

    test('upright and facing north', () => looks(east, sky, north * -1, north));
    test('flat on a table it looks into the ground', () => looks(east, north, sky, sky * -1));
    test('turned on its side it still looks north', () => looks(sky, east * -1, north * -1, north));
    test('held overhead it looks straight up', () => looks(east, north * -1, sky * -1, sky));
    test('facing east', () => looks(north * -1, sky, east * -1, east));

    test('in free fall or along the field there is no telling', () {
      expect(heldBy(push: const (x: 0, y: 0, z: 0), field: field), isNull);
      expect(heldBy(push: up, field: up), isNull);
    });

    test('the gyroscope turns it the right way, and at once', () {
      final (push, pull) = feel(east, sky, north * -1);
      final hand = SteadyHand()
        ..step(
          .02,
          measured: heldBy(push: push, field: pull),
        );
      // About the phone's own upright axis, anticlockwise from above: from
      // north towards west.
      for (var i = 0; i < 50; i++) {
        hand.step(.02, spin: const (x: 0, y: math.pi / 4, z: 0));
      }
      expect(degrees(aheadOf(hand.held!).azimuth) % 360, closeTo(315, 1));
    });

    test('a shaky compass is smoothed, and a wrong start forgotten', () {
      final (push, pull) = feel(east, sky, north * -1);
      final right = heldBy(push: push, field: pull)!;
      final hand = SteadyHand()..held = Turn.aboutZ(.6).after(right);
      const still = (x: 0.0, y: 0.0, z: 0.0);
      for (var i = 0; i < 250; i++) {
        hand.step(.02, spin: still, measured: Turn.aboutZ(i.isEven ? .12 : -.12).after(right));
      }
      expect(aheadOf(hand.held!).angleTo(north), lessThan(radians(1)));
    });

    test("the phone's own magnets are found by turning it about", () {
      const own = (x: 180.0, y: -95.0, z: 240.0);
      final care = CompassCare()..clean(field + own);
      expect(care.trusted, isFalse);
      for (var i = 0; i < 90; i++) {
        final held = Turn.aboutX(i * .31).after(Turn.aboutY(i * .17)).after(Turn.aboutZ(i * .07));
        care.clean(held(field) + own);
      }
      expect(care.trusted, isTrue);
      expect((care.clean(field + own) - field).length, lessThan(1));
    });

    test('a phone that is clean already stays as it is', () {
      final care = CompassCare();
      expect((care.clean(field) - field).length, lessThan(1e-9));
      expect(care.trusted, isTrue);
    });
  });
}
