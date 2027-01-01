/// What can be walked in the days of a long weekend. No widgets.
library;

import '../../domain/domain.dart';
import 'trek_status.dart';

/// A trek that fits, and the group that leaves for it in those days.
typedef Outing = ({Trek trek, OpenDate? date});

/// The treks in season all through [free] that take no longer than it.
///
/// A group that walks in just those days comes first, then the longest that
/// still leaves a day for the road, then those that fill every day. What is
/// restricted today comes last: it may be open again by then. So does what has
/// danger of avalanches. What is closed until further notice is left out.
List<Outing> outingsIn(
  Break free,
  Iterable<Trek> treks,
  List<OpenDate> Function(Trek trek) datesOf,
) {
  final found = <Outing>[
    for (final trek in treks)
      if (!trek.isClosed && trek.days <= free.length && _inSeason(trek, free))
        (
          trek: trek,
          date: datesOf(trek)
              .where((date) => free.holds(date.batch.start, date.batch.end))
              .firstOrNull,
        ),
  ];
  int rank(Outing outing) => warningOf(outing.trek, free) != null
      ? 3
      : outing.date != null
      ? 0
      : outing.trek.days < free.length
      ? 1
      : 2;
  return found..sort((a, b) {
    final byRank = rank(a) - rank(b);
    if (byRank != 0) return byRank;
    final byDays = b.trek.days - a.trek.days;
    return byDays != 0 ? byDays : a.trek.name.compareTo(b.trek.name);
  });
}

/// What stands in the way of [trek] in the days of [free], null for nothing we
/// know of.
TrekNote? warningOf(Trek trek, Break free) =>
    shutNote(trek) ?? avalancheNote(trek, free.from.month) ?? avalancheNote(trek, free.to.month);

/// The treks one day too long for [free].
List<Trek> oneDayShortOf(Break free, Iterable<Trek> treks) => [
  for (final trek in treks)
    if (warningOf(trek, free) == null && trek.days == free.length + 1 && _inSeason(trek, free))
      trek,
];

bool _inSeason(Trek trek, Break free) =>
    trek.isInSeason(free.from.month) && trek.isInSeason(free.to.month);

/// What the trek leaves of the days, "2 days, 2 left for the road".
String useOf(Break free, Trek trek) {
  final left = free.length - trek.days;
  final takes = trek.days == 1 ? '1 day' : '${trek.days} days';
  return left == 0 ? '$takes, none left for the road' : '$takes, $left left for the road';
}
