import '../dates.dart';
import '../json.dart';

/// What a booking adds on top of the trek itself. Applies to everyone in it.
class Extras {
  const Extras({this.offloading = false, this.transport = false, this.gearIds = const {}});

  /// A mule or porter carries the rucksacks.
  final bool offloading;

  /// A seat in the shared vehicle to the trailhead and back.
  final bool transport;

  /// Rented gear, by [GearItem] id.
  final Set<String> gearIds;

  bool get isEmpty => !offloading && !transport && gearIds.isEmpty;

  Extras copyWith({bool? offloading, bool? transport, Set<String>? gearIds}) => Extras(
    offloading: offloading ?? this.offloading,
    transport: transport ?? this.transport,
    gearIds: gearIds ?? this.gearIds,
  );

  Json toJson() => {
    'offloading': offloading,
    'transport': transport,
    'gearIds': [...gearIds],
  };

  factory Extras.fromJson(Json j) => Extras(
    offloading: j.flag('offloading'),
    transport: j.flag('transport'),
    gearIds: j.texts('gearIds').toSet(),
  );
}

/// The bill, in whole rupees. `total == base + extras - discount + gst`.
class Fare {
  const Fare({required this.base, required this.extras, required this.discount, required this.gst});

  /// Worked out in integers throughout, so the lines on the bill always add up
  /// to the total that was charged.
  factory Fare.compute({
    required int pricePerHead,
    required int heads,
    required int days,
    Extras extras = const Extras(),
    Map<String, int> gearPrices = const {},
    int discountPct = 0,
  }) {
    final gearPerDay = extras.gearIds.fold(0, (sum, id) => sum + (gearPrices[id] ?? 0));
    final extrasPerHead =
        (extras.offloading ? offloadPerDayInr * days : 0) +
        (extras.transport ? transportInr : 0) +
        gearPerDay * days;

    final base = pricePerHead * heads;
    final added = extrasPerHead * heads;
    final discount = _percentOf(base, discountPct);
    return Fare(
      base: base,
      extras: added,
      discount: discount,
      gst: _percentOf(base + added - discount, gstPct),
    );
  }

  /// GST on tour packages.
  static const gstPct = 5;

  /// Per rucksack, per day.
  static const offloadPerDayInr = 350;

  /// Per person, there and back.
  static const transportInr = 1200;

  /// What a group of [heads] booking together gets off the base price.
  static int groupDiscountPct(int heads) => switch (heads) {
    >= 6 => 10,
    >= 4 => 5,
    _ => 0,
  };

  final int base;
  final int extras;
  final int discount;
  final int gst;

  int get total => base + extras - discount + gst;

  /// What one of [heads] people on this fare paid, the group discount and their
  /// part of the extras included.
  Fare shareOf(int heads) => Fare(
    base: base ~/ heads,
    extras: extras ~/ heads,
    discount: discount ~/ heads,
    gst: gst ~/ heads,
  );

  Fare operator -(Fare other) => Fare(
    base: base - other.base,
    extras: extras - other.extras,
    discount: discount - other.discount,
    gst: gst - other.gst,
  );

  /// Rounds half a rupee up.
  static int _percentOf(int amount, int pct) => (amount * pct + 50) ~/ 100;

  Json toJson() => {'base': base, 'extras': extras, 'discount': discount, 'gst': gst};

  factory Fare.fromJson(Json j) => Fare(
    base: j.whole('base'),
    extras: j.whole('extras'),
    discount: j.whole('discount'),
    gst: j.whole('gst'),
  );

  @override
  bool operator ==(Object other) =>
      other is Fare &&
      other.base == base &&
      other.extras == extras &&
      other.discount == discount &&
      other.gst == gst;

  @override
  int get hashCode => Object.hash(base, extras, discount, gst);
}

/// Cancel at least [minDays] before the start and get [percent] back.
class RefundBand {
  const RefundBand({required this.minDays, required this.percent});

  final int minDays;
  final int percent;
}

abstract final class RefundPolicy {
  /// Furthest from the start date first. Kept as data so the booking screen
  /// draws exactly the rule that will be applied.
  static const bands = [
    RefundBand(minDays: 30, percent: 95),
    RefundBand(minDays: 15, percent: 70),
    RefundBand(minDays: 7, percent: 40),
    RefundBand(minDays: 0, percent: 0),
  ];

  /// How long people may leave with everything after the organiser has changed
  /// the days they booked.
  static const daysAfterMove = 7;

  /// The last day for that, when a batch is moved on [now]. Once it sets off
  /// nobody can cancel, so the day it starts is the last one at most.
  static DateTime freeUntil(DateTime newStart, DateTime now) {
    final last = now.dateOnly.plusDays(daysAfterMove);
    return newStart.isBefore(last) && !newStart.isBefore(now.dateOnly) ? newStart : last;
  }

  static int percentFor(DateTime startDate, DateTime now) {
    final daysLeft = now.daysUntil(startDate);
    for (final band in bands) {
      if (daysLeft >= band.minDays) return band.percent;
    }
    return 0;
  }

  /// When the organiser calls a batch off, trekkers get everything back
  /// however late it is. So they do when its days were changed and they leave
  /// by [freeUntil], and for as long as there is [noOrganiser] to run it.
  static int refundFor(
    int fareTotal,
    DateTime startDate,
    DateTime now, {
    bool cancelledByOrganiser = false,
    bool noOrganiser = false,
    DateTime? freeUntil,
  }) => cancelledByOrganiser || noOrganiser || (freeUntil != null && now.daysUntil(freeUntil) >= 0)
      ? fareTotal
      : fareTotal * percentFor(startDate, now) ~/ 100;
}
