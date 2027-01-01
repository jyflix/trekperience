import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/util/format.dart';

void main() {
  group('how long ago', () {
    final saturday = DateTime(2027, 1, 9, 7, 40);
    String ago(DateTime then) => Format.ago(then, saturday);

    test('minutes and hours on the way through a day', () {
      expect(ago(DateTime(2027, 1, 9, 7, 39, 30)), 'just now');
      expect(ago(DateTime(2027, 1, 9, 7, 28)), '12 min ago');
      expect(ago(DateTime(2027, 1, 8, 22, 40)), '9 h ago');
    });

    test('then days as the calendar counts them', () {
      expect(ago(DateTime(2027, 1, 8, 7, 30)), 'yesterday');
      // Less than 48 hours back, and still not yesterday.
      expect(ago(DateTime(2027, 1, 7, 9, 15)), '2 days ago');
      expect(ago(DateTime(2027, 1, 7, 23, 50)), '2 days ago');
      expect(ago(DateTime(2027, 1, 3, 23, 50)), '6 days ago');
      expect(ago(DateTime(2027, 1, 2, 23, 50)), '2 Jan');
      expect(ago(DateTime(2026, 12, 20)), '20 Dec 2026');
    });
  });

  test('cold is written with a real minus', () {
    expect(Format.degrees(-9.4), '−9°');
    expect(Format.degrees(-.2), '0°');
    expect(Format.celsius(-15), '−15\u00a0°C');
    expect(Format.celsius(34), '34\u00a0°C');
  });

  test('things in a row end with a word', () {
    expect(Format.list([]), '');
    expect(Format.list(['snow']), 'snow');
    expect(Format.list(['snow', 'lakes', 'forest']), 'snow, lakes and forest');
    expect(Format.list(['snow', 'lakes'], 'or'), 'snow or lakes');
  });

  test('a name joins a sentence, and a short form keeps its letters', () {
    expect(Format.inSentence('Forest entry permit'), 'forest entry permit');
    expect(Format.inSentence('KFDC camping permit'), 'KFDC camping permit');
    expect(Format.inSentence('Inner Line Permit'), 'Inner Line Permit');
    expect(Format.inSentence('A form'), 'A form');
    expect(Format.capital('week 2'), 'Week 2');
  });

  test('the greeting follows the clock', () {
    String at(int hour) => Format.greeting(DateTime(2027, 1, 9, hour));
    expect(
      [at(3), at(4), at(12), at(17)],
      ['Good evening', 'Good morning', 'Good afternoon', 'Good evening'],
    );
  });
}
