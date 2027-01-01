import '../core/util/format.dart';
import '../domain/domain.dart';
import 'catalog/gear_data.dart';
import 'weather/seasonal.dart';

export 'weather/seasonal.dart' show coldestNight;

/// What [trek] calls for in [month]. The packing list, the rental and a
/// leader's briefing all read it from here, so that they cannot disagree.
///
/// The sleeping bag is the one that suits the nights, and says how cold they
/// get.
List<GearItem> gearFor(Trek trek, int month, [List<GearItem> catalog = gearCatalog]) {
  final nightC = coldestNight(trek, month);
  return [
    for (final item in PackingList.forTrek(
      trek,
      month,
      catalog,
      nightC: nightC,
      rainPct: rainyDaysPct(trek, month),
    ))
      if (item.comfortC == null)
        item
      else
        item.copyWith(why: '${nightsIn(trek, month)}. ${item.why}'),
  ];
}

/// "Nights down to −12 °C in January".
String nightsIn(Trek trek, int month) =>
    'Nights down to ${Format.celsius(coldestNight(trek, month))} in ${Format.month(month)}';

/// What an organiser lends out for [trek] in [month], what nobody should go
/// without first. Without a sleeping bag when none of them is warm enough.
List<GearItem> rentableFor(Trek trek, int month) {
  final gear = gearFor(trek, month);
  return [
    for (final needed in const [true, false])
      for (final item in gear)
        if (item.rentPerDayInr != null && item.essential == needed) item,
  ];
}

final _bags = {
  for (final item in gearCatalog)
    if (item.comfortC != null) item.id,
};

/// [picked] when the date moves to another [month]: what that month does not
/// call for is left out, and the sleeping bag becomes the one for its nights.
Set<String> gearMovedTo(Trek trek, int month, Set<String> picked) {
  return {
    for (final item in rentableFor(trek, month))
      if (picked.contains(item.id) || (item.comfortC != null && picked.any(_bags.contains)))
        item.id,
  };
}

/// What of [picked] nobody lends any more once it has become [moved]. A bag that
/// made way for a warmer or a lighter one is not missing.
Set<String> gearLeftOut(Set<String> picked, Set<String> moved) => {
  for (final id in picked.difference(moved))
    if (!_bags.contains(id) || !moved.any(_bags.contains)) id,
};

/// Said where a bag would be offered, when every one of them is too thin.
/// Null when one fits, or nobody sleeps out.
String? noBagFor(Trek trek, int month) =>
    gearFor(trek, month).any((item) => item.comfortC != null && item.rentPerDayInr == null)
    ? '${nightsIn(trek, month)}. None of the sleeping bags for rent is warm enough, so ask your '
          'organiser what you will sleep in.'
    : null;
