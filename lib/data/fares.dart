import '../domain/domain.dart';
import 'catalog/gear_data.dart';

/// What [heads] people pay for a batch. The booking screen shows this and the
/// store charges it, so the two can never disagree.
Fare fareFor(Batch batch, {required int heads, Extras extras = const Extras()}) => Fare.compute(
  pricePerHead: batch.priceInr,
  heads: heads,
  days: batch.days,
  extras: extras,
  gearPrices: {for (final item in gearCatalog) item.id: ?item.rentPerDayInr},
  discountPct: Fare.groupDiscountPct(heads),
);
