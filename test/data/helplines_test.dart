import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/helplines_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/domain.dart';

String _digits(String number) => number.replaceAll(RegExp(r'\D'), '');

void main() {
  List<String> numbersIn(List<Helpline> lines) => [
    for (final line in lines)
      for (final number in line.numbers) _digits(number),
  ];

  test('Uttarakhand: 112, the district, the state, the country', () {
    final lines = helplinesFor(helplines, 'Uttarakhand', district: 'Uttarkashi');
    expect(lines[0].number, '112');
    expect(lines[1].district, 'Uttarkashi');
    expect(lines.where((line) => line.district != null), hasLength(1));

    final firstNational = lines.indexWhere((line) => line.states.isEmpty, 1);
    expect(lines.sublist(2, firstNational), isNotEmpty);
    expect(lines.sublist(2, firstNational).every((line) => line.worksIn('Uttarakhand')), isTrue);
    expect(lines.sublist(firstNational).every((line) => line.states.isEmpty), isTrue);
    expect(lines.singleWhere((line) => line.numbers.contains('1070')).states, ['Uttarakhand']);

    final everywhere = helplinesFor(helplines, 'Uttarakhand');
    expect({for (final line in everywhere) ?line.district}.length, greaterThan(1));
  });

  test('Ladakh: its own numbers, and the national ambulance', () {
    final lines = helplinesFor(helplines, 'Ladakh', district: 'Leh');
    expect(lines[0].number, '112');
    expect(lines[1].states, ['Ladakh']);
    expect(numbersIn(lines), contains('108'));
  });

  test('Andaman: its own ambulance instead of the national one', () {
    final lines = helplinesFor(
      helplines,
      'Andaman and Nicobar Islands',
      district: 'North and Middle Andaman',
    );
    expect(lines.first.number, '112');
    expect(lines.singleWhere((line) => line.name == 'Ambulance').numbers, ['102']);
    expect(numbersIn(lines), isNot(contains('108')));
    expect(lines.where((line) => line.numbers.contains('1554')), hasLength(1));
  });

  test('West Bengal: the women helpline it does not run is left out', () {
    expect(numbersIn(helplinesFor(helplines, 'West Bengal')), isNot(contains('181')));
    expect(numbersIn(helplinesFor(helplines, 'Sikkim')), contains('181'));
  });

  test('every trek gets 112 first and no number twice', () {
    for (final trek in catalogTreks) {
      final lines = helplinesFor(helplines, trek.state, district: trek.district);
      final numbers = numbersIn(lines);
      expect(numbers.first, '112', reason: trek.id);
      expect(numbers.toSet(), hasLength(numbers.length), reason: trek.id);
      expect(lines.every((line) => line.worksIn(trek.state)), isTrue, reason: trek.id);
    }
  });

  test('a number that is already listed is left out, the rest of the entry stays', () {
    const all = [
      Helpline(name: 'All', numbers: ['112'], detail: ''),
      Helpline(name: 'Desk', numbers: ['011-1078', '1070'], detail: 'A'),
      Helpline(name: 'State', numbers: ['1070'], detail: '', states: ['Goa']),
    ];
    final lines = helplinesFor(all, 'Goa');
    expect(lines.map((line) => line.name), ['All', 'State', 'Desk']);
    expect(lines.last.numbers, ['011-1078']);
    expect(lines.last.detail, 'A');
  });
}
