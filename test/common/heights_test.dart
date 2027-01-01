import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/common/heights.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/models/trek.dart';

import '../support/reading.dart';

/// Everything that is written about a trek in sentences.
Iterable<String> _texts(Trek trek) => [
  trek.tagline,
  trek.story,
  ...trek.highlights,
  for (final day in trek.itinerary) ...[day.title, day.note],
  for (final permit in trek.permits) ...[permit.name, permit.where, permit.note],
  trek.gettingThere,
  trek.signal,
  trek.water,
  trek.safetyNote,
  trek.accessNote,
];

void main() {
  for (final (metres, feet) in const [
    ('a broad snow slope to 3,734 m.', 'a broad snow slope to 12,250 ft.'),
    ('The alert above 2,900 m ran on', 'The alert above 9,510 ft ran on'),
    ('from 3,000 to 3,400 m in the dark', 'from 9,840 to 11,150 ft in the dark'),
    ('Camps lie at 3,000–3,400 m', 'Camps lie at 9,840–11,150 ft'),
    ('A 500 m climb', 'A 1,640 ft climb'),
    (
      'Go down at once, usually 300 to 1,000 m, until the symptoms go.',
      'Go down at once, usually 980 to 3,280 ft, until the symptoms go.',
    ),
    ('Go down at least 1,000 m, or until', 'Go down at least 3,280 ft, or until'),
    (
      'First 130 m back up, then over 1,000 m down',
      'First 430 ft back up, then over 3,280 ft down',
    ),
    (
      'near 3,070 m, which adds 360 m to the summit climb', //
      'near 10,070 ft, which adds 1,180 ft to the summit climb',
    ),
    (
      'Above 3,000 m, do not raise the height you sleep at by more than 500 m a night.',
      'Above 9,840 ft, do not raise the height you sleep at by more than 1,640 ft a night.',
    ),
    ('The biggest climb is 650 m in a day.', 'The biggest climb is 2,130 ft in a day.'),
    ('your highest night is 900 m.', 'your highest night is 2,950 ft.'),
    ('Shrivardhan, 826 m, with Shirota lake', 'Shrivardhan, 2,710 ft, with Shirota lake'),
  ]) {
    test('a height: "$metres"', () => expect(heightsInFeet(metres), asWritten(feet)));
  }

  for (final distance in const [
    'The hut is 600 m further on.',
    'Turn left after 800 m.',
    'Walk 1,200 m along the stream.',
    'The gate is 700 m down the road.',
    'Two bridges, 550 m apart.',
    'Fill bottles at the last stream, about 300 m below the pond.',
    'The spring is 600 m from camp.',
    'Over 1,600 m of good path.',
    'It is 600 to 700 m to the temple.',
    'a single root bridge about 30 m long',
    'The 100 m race, 5 m/s, 40 m² and 4x4 m',
    'Carry ₹2,500 more',
    'restricted above 15,000 ft',
  ]) {
    test('not a height, or nobody can tell: "$distance"', () {
      expect(heightsInFeet(distance), distance);
    });
  }

  test('the catalogue keeps no height in metres, and no length in feet', () {
    final left = <String>[];
    for (final trek in catalogTreks) {
      for (final text in _texts(trek)) {
        for (final m in RegExp(r'[^.;,]*\b[\d,]+ m\b[^.;,]*').allMatches(heightsInFeet(text))) {
          left.add(m[0]!.trim());
        }
      }
    }
    expect(left, [
      'about 300 m below the pond',
      'was found dead about 400 m above Gulling camp',
      'a single root bridge about 30 m long',
    ]);
  });
}
