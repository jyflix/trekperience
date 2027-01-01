import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/gear_for.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';

/// What the list was made for, and the two ways to use it.
class PackingIntro extends StatelessWidget {
  const PackingIntro({required this.trek, required this.month, required this.booked, super.key});

  final Trek trek;
  final int month;
  final bool booked;

  @override
  Widget build(BuildContext context) {
    final conditions = PackingList.conditionsFor(trek, month);
    final expect = [
      if (conditions.contains(GearWhen.snow)) 'snow',
      if (conditions.contains(GearWhen.monsoon)) 'rain',
      if (conditions.contains(GearWhen.high)) 'heights above 3,500 m',
    ];
    final made =
        'For ${Format.month(month)}'
        '${expect.isEmpty ? '' : ': ${expect.join(' and ')}'}.';
    return Text(
      '$made ${booked ? '' : 'Book a date and the list follows it. '}'
      'Tap a thing to pack it, or hold it and carry it to the bag.',
      style: Type.small.soft(context),
    );
  }
}

/// The sleeping bag among the [rented] things when it is not made for the
/// nights of [trek] in [month]. Bookings from before there were warmer ones
/// may hold such a bag, and an organiser may have moved the date.
GearItem? thinBagIn(Set<String> rented, Trek trek, int month) {
  final nightC = coldestNight(trek, month);
  final bags = [
    for (final item in gearCatalog)
      if (item.comfortC != null && rented.contains(item.id)) item,
  ];
  return bags.any((bag) => bag.comfortC! <= nightC) ? null : bags.firstOrNull;
}

/// Says so, and leads to the people who can change it.
class ThinBag extends StatelessWidget {
  const ThinBag(this.bag, {required this.trip, super.key});

  final GearItem bag;
  final Trip trip;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TrailRow(
      leading: Icon(Icons.ac_unit_rounded, color: context.palette.warn),
      title: 'The sleeping bag you rented is too thin',
      detail:
          'It is made for ${Format.celsius(bag.comfortC!)}. '
          '${nightsIn(trip.trek, trip.batch.start.month)}. Ask in the batch room for a warmer one.',
      onTap: () => context.push(Routes.room(trip.batch.id)),
    ),
  );
}
