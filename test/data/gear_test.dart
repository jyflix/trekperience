import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/gear_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/gear_for.dart';
import 'package:trekperience/domain/domain.dart';

/// What the packing list and the rental make of the treks that ship with the
/// app.
void main() {
  Trek trekOf(String id) => catalogTreks.firstWhere((trek) => trek.id == id);
  Map<String, GearItem> listOf(String id, int month) => {
    for (final item in gearFor(trekOf(id), month)) item.id: item,
  };
  GearItem bagOf(Trek trek, int month) =>
      gearFor(trek, month).singleWhere((item) => item.comfortC != null);

  test('the sleeping bag is made for the nights of the trek and the month', () {
    for (final trek in catalogTreks.where((trek) => trek.days > 1)) {
      for (final month in trek.bestMonths) {
        final night = coldestNight(trek, month), bag = bagOf(trek, month);
        final what = '${trek.id} in $month: $night °C, ${bag.name}';
        expect(night, lessThanOrEqualTo(trek.nightTempC), reason: what);
        expect(bag.comfortC, lessThanOrEqualTo(night), reason: what);
      }
    }
    expect(bagOf(trekOf('brahmatal'), 1).comfortC, lessThanOrEqualTo(-10));
    expect(bagOf(trekOf('rajmachi'), 1).comfortC, greaterThan(0));
  });

  test('the reason says how cold it gets, and when', () {
    expect(bagOf(trekOf('brahmatal'), 1).why, startsWith('Nights down to −12\u00a0°C in January.'));
  });

  test('a night colder than every bag there is to rent is not glossed over', () {
    final bag = bagOf(trekOf('chadar'), 1);
    expect(bag.rentPerDayInr, isNull);
    expect(bag.why, contains('Ask your organiser'));
  });

  test('a day trek needs no sleeping bag', () {
    expect(gearFor(trekOf('kalsubai'), 1).where((item) => item.comfortC != null), isEmpty);
  });

  test('unless the batch stays out for the night', () {
    final fort = trekOf('kalsubai');
    final bag = gearFor(fort, 1, days: 2).singleWhere((item) => item.comfortC != null);
    expect(bag.comfortC, lessThanOrEqualTo(coldestNight(fort, 1)));
    expect(rentableFor(fort, 1, days: 2).map((item) => item.id), contains(bag.id));
    expect(gearMovedTo(fort, 1, {bag.id}, days: 2), {bag.id});
    expect(gearMovedTo(fort, 1, {bag.id}), isEmpty);
  });

  test('the bag somebody rented before there were others is still the same bag', () {
    final old = gearCatalog.singleWhere((item) => item.id == 'sleeping-bag');
    expect((old.comfortC, old.rentPerDayInr), (0, 90));
  });

  test('a rented bag is swapped for the one that suits the new date', () {
    final trek = trekOf('brahmatal');
    final january = gearMovedTo(trek, 1, {'sleeping-bag', 'poles'});
    expect(january, {'sleeping-bag-minus-20', 'poles'});
    expect(gearLeftOut({'sleeping-bag', 'poles'}, january), isEmpty);
  });

  test('where no bag for rent is warm enough, none is offered and it is said', () {
    final chadar = trekOf('chadar');
    expect(rentableFor(chadar, 1).where((item) => item.comfortC != null), isEmpty);
    expect(noBagFor(chadar, 1), contains('None of the sleeping bags for rent is warm enough'));
    expect(gearLeftOut({'sleeping-bag'}, gearMovedTo(chadar, 1, {'sleeping-bag'})), {
      'sleeping-bag',
    });
    expect(noBagFor(trekOf('brahmatal'), 1), isNull);
  });

  test('snow glasses are for snow and height, sunglasses for the rest', () {
    for (final id in ['rajmachi', 'gokarna-coast', 'kudremukh']) {
      final list = listOf(id, 12);
      expect(list, isNot(contains('dark-glasses')), reason: id);
      expect(list['sunglasses']!.essential, isFalse, reason: id);
    }
    final snow = listOf('brahmatal', 1);
    expect(snow['dark-glasses']!.essential, isTrue);
    expect(snow, isNot(contains('sunglasses')));
  });

  test('warm and dry treks are spared what is for cold and wet', () {
    for (final id in ['rajmachi', 'gokarna-coast']) {
      final list = listOf(id, 1);
      for (final cold in ['thermals', 'padded-jacket', 'cap-gloves', 'microspikes', 'gaiters']) {
        expect(list, isNot(contains(cold)), reason: id);
      }
      expect(list['rain-jacket']!.essential, isFalse, reason: id);
    }
    expect(listOf('gokarna-coast', 1), isNot(contains('fleece')));
    expect(listOf('gokarna-coast', 1)['sun-cap']!.essential, isTrue);
    expect(listOf('rajmachi', 6)['rain-jacket']!.essential, isTrue);
  });

  test('cold nights ask for warm things, however low the mountain is', () {
    for (final (id, month) in [('meesapulimala', 1), ('dzukou-valley', 11)]) {
      final list = listOf(id, month);
      for (final warm in ['thermals', 'padded-jacket', 'cap-gloves']) {
        expect(list[warm]?.essential, isTrue, reason: '$warm on $id');
      }
    }
  });

  test('leech socks are for wet forest, not for the passes above it', () {
    expect(listOf('rajmachi', 7), contains('leech-socks'));
    expect(listOf('valley-of-flowers', 8), contains('leech-socks'));
    for (final id in ['leech-socks', 'repellent']) {
      expect(listOf('hampta-pass', 8), isNot(contains(id)));
      expect(listOf('brahmatal', 1), isNot(contains(id)));
    }
  });
}
