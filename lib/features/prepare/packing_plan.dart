import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/store/prepare.dart';
import '../../domain/domain.dart';
import 'gear_look.dart';

/// The list for a trek together with what the signed-in person has packed.
final packPlanProvider = Provider.autoDispose.family<PackPlan, String>(
  (ref, trekId) =>
      PackPlan(ref.watch(packingListProvider(trekId)), ref.watch(packingProvider(trekId))),
);

/// One line of a packing list: from the catalogue, or someone's own.
@immutable
class PackItem {
  PackItem.gear(GearItem gear, {bool isBag = false})
    : id = gear.id,
      name = gear.name,
      why = gear.why,
      category = gear.category,
      grams = gear.grams,
      rentPerDayInr = gear.rentPerDayInr,
      // Whatever else stays at home, something has to carry the rest.
      essential = gear.essential || isBag,
      worn = gear.worn;

  PackItem.own(CustomItem item)
    : id = item.id,
      name = item.name,
      why = '',
      category = null,
      grams = null,
      rentPerDayInr = null,
      essential = false,
      worn = false;

  final String id;
  final String name;

  /// Why it earns its place. Empty for people's own things: they know.
  final String why;

  /// Null for something people added themselves.
  final GearCategory? category;

  /// Null when nobody has weighed it.
  final int? grams;
  final int? rentPerDayInr;
  final bool essential;
  final bool worn;

  bool get isOwn => category == null;
}

/// How far the packing has got, and what it weighs.
@immutable
class PackPlan {
  PackPlan(List<GearItem> gear, Packing packing)
    : this._(gear, packing, gear.any((item) => item.id == 'rucksack') ? 'rucksack' : 'daypack');

  PackPlan._(List<GearItem> gear, Packing packing, this.bagId)
    : items = [
        for (final item in gear) PackItem.gear(item, isBag: item.id == bagId),
        for (final item in packing.custom) PackItem.own(item),
      ],
      _ticked = packing.packed;

  final List<PackItem> items;
  final Set<String> _ticked;

  /// The bag everything else goes in: the rucksack, or on a day trek the
  /// daypack. Ticking it gives the drawn bag its colour.
  final String bagId;

  /// What the lesson "Packing a rucksack" says to aim for on most Himalayan
  /// treks, water included. The catalogue has no advice by body weight.
  static const aimGrams = 10000;

  /// The bottles on the list hold two litres, and "every litre you fill adds a
  /// kilo".
  static const waterGrams = 2000;
  static const _bottles = 'bottles';

  GearLook lookOf(PackItem item) =>
      item.id == bagId ? GearLook.of('rucksack') : GearLook.of(item.id, item.category);

  bool isIn(PackItem item) => _ticked.contains(item.id);

  late final List<PackItem> packed = [
    for (final item in items)
      if (isIn(item)) item,
  ];

  late final List<PackItem> left = [
    for (final item in items)
      if (!isIn(item)) item,
  ];

  /// On your back: everything packed, apart from what you wear to walk in.
  late final int carriedGrams = _sum(packed.where((item) => !item.worn));

  /// On your body, so not in the rucksack.
  late final int wornGrams = _sum(packed.where((item) => item.worn));

  late final bool hasBottles = packed.any((item) => item.id == _bottles);

  int get withWaterGrams => carriedGrams + (hasBottles ? waterGrams : 0);

  late final int essentials = items.where((item) => item.essential).length;
  late final int essentialsIn = packed.where((item) => item.essential).length;

  /// Every essential is in. The rest is a choice, and each choice weighs
  /// something, so this is when the bag counts as packed.
  bool get ready => essentials > 0 && essentialsIn == essentials;

  /// The list by category, in the order of the enum, people's own things last.
  late final List<(GearCategory?, List<PackItem>)> sections = [
    for (final category in [...GearCategory.values, null])
      if ([
            for (final item in items)
              if (item.category == category) item,
          ]
          case final some when some.isNotEmpty)
        (category, some),
  ];

  static int _sum(Iterable<PackItem> some) =>
      some.fold(0, (total, item) => total + (item.grams ?? 0));
}

/// "370 g", "1.6 kg".
String weightOf(int grams) {
  if (grams < 1000) return '$grams g';
  final kilos = (grams / 1000).toStringAsFixed(1);
  return '${kilos.endsWith('.0') ? kilos.substring(0, kilos.length - 2) : kilos} kg';
}
