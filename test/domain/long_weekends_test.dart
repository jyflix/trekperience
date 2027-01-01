import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/holidays_data.dart';
import 'package:trekperience/domain/domain.dart';

String _say(Break one) {
  String day(DateTime d) => '${d.day}.${d.month}.';
  return '${day(one.from)}-${day(one.to)} '
      '${one.holidays.map((off) => off.holiday.name).join(', ')}'
      '${one.leave.isEmpty ? '' : ' + ${one.leave.map(day).join(' ')}'}';
}

List<String> _in2027(int leave, {bool saturdays = false, DateTime? from}) {
  final today = from ?? DateTime(2027);
  return [
    for (final one in longWeekends(
      today: today,
      holidays: holidaysFrom(today),
      leave: leave,
      worksSaturdays: saturdays,
    ))
      if (one.to.year == 2027) _say(one),
  ];
}

void main() {
  group('long weekends', () {
    test('without leave are holidays next to a weekend', () {
      expect(_in2027(0), [
        '26.3.-28.3. Good Friday',
        '17.4.-19.4. Mahavir Jayanti',
        '15.5.-17.5. Bakrid',
        '29.10.-31.10. Diwali',
      ]);
    });

    test('with a day of leave cross the gap between two days off', () {
      expect(_in2027(1), [
        '23.1.-26.1. Republic Day + 25.1.',
        '20.3.-23.3. Holi + 22.3.',
        '26.3.-28.3. Good Friday',
        '15.4.-19.4. Ram Navami, Mahavir Jayanti + 16.4.',
        '15.5.-17.5. Bakrid',
        '20.5.-23.5. Buddha Purnima + 21.5.',
        '29.10.-31.10. Diwali',
      ]);
    });

    test('with three days of leave twice become nine days', () {
      final found = _in2027(3);
      expect(found, contains('20.3.-28.3. Holi, Good Friday + 22.3. 24.3. 25.3.'));
      expect(found, contains('15.5.-23.5. Bakrid, Buddha Purnima + 18.5. 19.5. 21.5.'));
      // Three days of leave buy no more here than one does.
      expect(found, contains('23.1.-26.1. Republic Day + 25.1.'));
    });

    test('never ask for more leave than there is, and never for nothing', () {
      for (final saturdays in [true, false]) {
        for (var leave = 0; leave <= 5; leave++) {
          final found = longWeekends(
            today: DateTime(2027),
            holidays: holidaysFrom(DateTime(2027)),
            leave: leave,
            worksSaturdays: saturdays,
          );
          for (final (i, one) in found.indexed) {
            expect(one.leave.length, lessThanOrEqualTo(leave), reason: _say(one));
            expect(one.length, greaterThanOrEqualTo(3), reason: _say(one));
            expect(one.holidays, isNotEmpty);
            expect(one.why(one.from), isNot(FreeBy.leave), reason: _say(one));
            expect(one.why(one.to), isNot(FreeBy.leave), reason: _say(one));
            if (i > 0) expect(one.from.isAfter(found[i - 1].to), isTrue, reason: _say(one));
          }
        }
      }
    });

    test('are shorter for those who work on Saturdays', () {
      expect(_in2027(0, saturdays: true), isEmpty);
      expect(_in2027(1, saturdays: true), contains('26.3.-28.3. Good Friday + 27.3.'));
      expect(
        _in2027(2, saturdays: true),
        contains('15.4.-19.4. Ram Navami, Mahavir Jayanti + 16.4. 17.4.'),
      );
    });

    test('that have begun are over', () {
      expect(_in2027(1, from: DateTime(2027, 1, 22)).first, startsWith('23.1.'));
      expect(_in2027(1, from: DateTime(2027, 1, 23)).first, startsWith('20.3.'));
    });

    test('tell the days apart', () {
      final one = longWeekends(
        today: DateTime(2027),
        holidays: holidaysFrom(DateTime(2027)),
        leave: 1,
      ).first;
      expect(one.days.map(one.why), [FreeBy.weekend, FreeBy.weekend, FreeBy.leave, FreeBy.holiday]);
      expect(one.length, 4);
      expect(one.gift, 3);
      expect(one.holds(DateTime(2027, 1, 23), DateTime(2027, 1, 24)), isTrue);
      expect(one.holds(DateTime(2027, 1, 26), DateTime(2027, 1, 27)), isFalse);
    });
  });

  group('the list of holidays', () {
    test('has the 17 days of 2027 in order', () {
      final days = holidaysFrom(DateTime(2027)).where((off) => off.date.year == 2027).toList();
      expect(days, hasLength(17));
      expect([for (final off in days) off.date], [...days.map((off) => off.date)]..sort());
      expect(lastFullYear, 2027);
    });

    test('knows only the fixed dates of a year whose list is not out', () {
      final next = holidaysFrom(DateTime(2027, 11, 20));
      expect(next.map((off) => '${off.holiday.name} ${off.date.year}'), [
        'Christmas 2027',
        'Republic Day 2028',
        'Independence Day 2028',
        'Gandhi Jayanti 2028',
        'Christmas 2028',
      ]);
    });
  });
}
