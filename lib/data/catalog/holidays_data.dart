import '../../domain/dates.dart';
import '../../domain/long_weekends.dart';

/// Public holidays as the central government keeps them in its offices in
/// Delhi: the 14 kept all over India, and Holi, Ram Navami and Janmashtami.
///
/// From the Office Memorandum of the Department of Personnel and Training,
/// F. No. 12/2/2023-JCA of 16 July 2026, as several sites print it. The
/// memorandum itself could not be opened when this was written; the moons of
/// 2027 were worked out to check the dates that follow them.
///
/// The list for the next year comes out in summer. Add it here.
const _years = {
  2027: [
    Holiday('Republic Day', 1, 26),
    Holiday('Eid ul-Fitr', 3, 10, followsMoon: true),
    Holiday('Holi', 3, 23),
    Holiday('Good Friday', 3, 26),
    Holiday('Ram Navami', 4, 15),
    Holiday('Mahavir Jayanti', 4, 19),
    Holiday('Bakrid', 5, 17, followsMoon: true),
    Holiday('Buddha Purnima', 5, 20),
    Holiday('Muharram', 6, 16, followsMoon: true),
    Holiday('Independence Day', 8, 15),
    Holiday('Milad un-Nabi', 8, 15, followsMoon: true),
    Holiday('Janmashtami', 8, 25),
    Holiday('Gandhi Jayanti', 10, 2),
    Holiday('Dussehra', 10, 9),
    Holiday('Diwali', 10, 29),
    Holiday('Guru Nanak Jayanti', 11, 14),
    Holiday('Christmas', 12, 25),
  ],
};

/// The same date every year, whatever else the list will say.
const _everyYear = [
  Holiday('Republic Day', 1, 26),
  Holiday('Independence Day', 8, 15),
  Holiday('Gandhi Jayanti', 10, 2),
  Holiday('Christmas', 12, 25),
];

const holidaysCheckedOn = '2027-01-01';

/// The last year with a full list. After it only the fixed dates are known.
final lastFullYear = _years.keys.reduce((a, b) => a > b ? a : b);

/// The holidays from [day] until the end of the year after.
List<DayOff> holidaysFrom(DateTime day) => [
  for (final year in [day.year, day.year + 1])
    for (final holiday in _years[year] ?? _everyYear)
      if (DateTime(year, holiday.month, holiday.day) case final date
          when !date.isBefore(day.dateOnly))
        (date: date, holiday: holiday),
];
