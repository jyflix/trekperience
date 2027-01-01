import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import 'sample.dart';

GearItem _item(String id, Set<GearWhen> when) =>
    GearItem(id: id, name: id, category: GearCategory.wear, grams: 1, why: '', when: when);

void main() {
  test('packs for the month and the mountain', () {
    final high = ridge.copyWith(
      high: const GeoSpot(name: 'Top', altitudeM: 3810, lat: 31, lng: 78),
    );
    expect(PackingList.conditionsFor(high, 1), {
      GearWhen.always,
      GearWhen.snow,
      GearWhen.high,
      GearWhen.multiDay,
      GearWhen.coldNights,
    });
    expect(PackingList.conditionsFor(high, 8), {
      GearWhen.always,
      GearWhen.monsoon,
      GearWhen.wetForest,
      GearWhen.high,
      GearWhen.multiDay,
      GearWhen.coldNights,
    });
  });

  test('expects no snow in the Sahyadri and no monsoon in Ladakh', () {
    final fort = ridge.copyWith(
      region: TrekRegion.sahyadri,
      days: 1,
      high: const GeoSpot(name: 'Fort', altitudeM: 1400, lat: 19, lng: 73),
    );
    expect(PackingList.conditionsFor(fort, 1), {GearWhen.always});
    expect(PackingList.conditionsFor(fort, 7), {
      GearWhen.always,
      GearWhen.monsoon,
      GearWhen.wetForest,
    });
    final ladakh = ridge.copyWith(region: TrekRegion.ladakh);
    expect(PackingList.conditionsFor(ladakh, 7), isNot(contains(GearWhen.monsoon)));
  });

  test('takes an item when any of its reasons apply, in catalogue order', () {
    final catalog = [
      _item('spikes', {GearWhen.snow}),
      _item('bottle', {GearWhen.always}),
      _item('poncho', {GearWhen.monsoon, GearWhen.high}),
    ];
    final ids = PackingList.forTrek(ridge, 8, catalog).map((item) => item.id);
    expect(ids, ['bottle', 'poncho']);
  });
}
