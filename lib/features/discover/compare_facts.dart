/// What sets two treks apart, and which of them to take. No widgets in here.
library;

import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'season_data.dart' show degrees;
import 'trek_status.dart' show shutNote;

/// One of the two treks being compared.
enum Side {
  a,
  b;

  Side get other => this == a ? b : a;
}

/// Writes metres in whichever unit this person uses.
typedef HeightWords = String Function(num metres);

/// Hours of walking in all. Days without a kilometre are spent on the road, so
/// their hours do not count.
int footHours(Trek trek) =>
    trek.itinerary.fold(0.0, (sum, day) => day.km > 0 ? sum + day.hours : sum).round();

/// A difference in one sentence, with the part that matters in its middle.
class Difference {
  const Difference(this.weight, this.lead, this.strong, this.rest);

  /// How much it matters. 1 is enough to choose by.
  final double weight;
  final String lead, strong, rest;

  @override
  String toString() => '$lead$strong$rest';
}

/// What someone would notice, biggest first. Small differences are left out.
List<Difference> differencesBetween(
  Trek a,
  Trek b, {
  required int month,
  required HeightWords height,
}) {
  final found = <Difference>[];
  void add(double weight, String lead, String strong, [String rest = '.']) {
    if (weight >= .35) found.add(Difference(weight, lead, strong, rest));
  }

  (Trek, Trek) order(bool first) => first ? (a, b) : (b, a);

  final up = a.high.altitudeM - b.high.altitudeM;
  final (higher, _) = order(up > 0);
  add(
    up.abs() / 500,
    '${higher.name} is ',
    '${height(up.abs())} higher',
    ', at ${height(higher.high.altitudeM)}.',
  );

  final days = a.days - b.days;
  final (longer, _) = order(days > 0);
  add(
    days.abs() / 1.5,
    '${longer.name} needs ',
    days.abs() == 1 ? 'one more day' : '${days.abs()} more days',
  );

  final km = a.distanceKm - b.distanceKm;
  final (further, nearer) = order(km > 0);
  final hours = footHours(further) - footHours(nearer);
  add(
    km.abs() / 12,
    '${further.name} has ',
    '${Format.km(km.abs())} more to walk',
    hours >= 2 ? ', about $hours hours.' : '.',
  );

  final (harder, easier) = order(a.difficulty.index > b.difficulty.index);
  add(
    1.3 * (a.difficulty.index - b.difficulty.index).abs(),
    '${harder.name} is ',
    harder.difficulty.label.toLowerCase(),
    ', ${easier.name} ${easier.difficulty.label.toLowerCase()}.',
  );

  if (a.days > 1 && b.days > 1) {
    final warmth = a.nightTempC - b.nightTempC;
    final (colder, _) = order(warmth < 0);
    add(
      warmth.abs() / 6,
      'Nights on ${colder.name} are ',
      '${warmth.abs()}° colder',
      ', around ${degrees(colder.nightTempC)} in season.',
    );
  }

  if (a.priceFromInr > 0 && b.priceFromInr > 0) {
    final price = a.priceFromInr - b.priceFromInr;
    final (dearer, _) = order(price > 0);
    add(price.abs() / 5000, '${dearer.name} costs ', '${Format.inr(price.abs())} more');
  }

  if (a.beginnerFriendly != b.beginnerFriendly) {
    final (gentle, other) = order(a.beginnerFriendly);
    add(
      1.1,
      '${gentle.name} can be ',
      'a first trek, with a guide',
      '. ${other.name} is not meant as one.',
    );
  }

  if (a.isInSeason(month) != b.isInSeason(month)) {
    final (now, _) = order(a.isInSeason(month));
    add(2, 'Only ${now.name} is ', 'at its best in ${Format.month(month)}');
  }

  return found..sort((x, y) => y.weight.compareTo(x.weight));
}

/// One fact about both treks.
class FigureRow {
  const FigureRow(
    this.label,
    this.a,
    this.b, {
    this.detailA,
    this.detailB,
    this.better,
    this.mark = '',
  });

  final String label;
  final String a, b;
  final String? detailA, detailB;

  /// The easier or cheaper one. Null when there is nothing in it.
  final Side? better;

  /// What [better] is: "lower", "cheaper".
  final String mark;
}

List<FigureRow> figuresOf(
  Trek a,
  Trek b, {
  required HeightWords height,
  ReadinessScore? readyA,
  ReadinessScore? readyB,
}) {
  Side? least(num x, num y) => x == y ? null : (x < y ? Side.a : Side.b);
  String night(Trek trek) =>
      trek.days > 1 ? 'Around ${degrees(trek.nightTempC)}' : 'Back by evening';
  final hoursA = footHours(a), hoursB = footHours(b);
  return [
    if (readyA != null && readyB != null)
      FigureRow(
        'How ready you are',
        '${readyA.score} of 100',
        '${readyB.score} of 100',
        detailA: readyA.label,
        detailB: readyB.label,
        better: least(readyB.score, readyA.score),
        mark: 'readier',
      ),
    FigureRow('Access', a.access.label, b.access.label),
    FigureRow(
      'Highest point',
      height(a.high.altitudeM),
      height(b.high.altitudeM),
      detailA: a.high.name,
      detailB: b.high.name,
      better: least(a.high.altitudeM, b.high.altitudeM),
      mark: 'lower',
    ),
    FigureRow(
      'Length',
      Format.days(a.days),
      Format.days(b.days),
      better: least(a.days, b.days),
      mark: 'shorter',
    ),
    FigureRow(
      'On foot',
      Format.km(a.distanceKm),
      Format.km(b.distanceKm),
      detailA: hoursA > 0 ? 'About $hoursA h' : null,
      detailB: hoursB > 0 ? 'About $hoursB h' : null,
      better: least(a.distanceKm, b.distanceKm),
      mark: 'less',
    ),
    FigureRow(
      'Grade',
      a.difficulty.label,
      b.difficulty.label,
      better: least(a.difficulty.index, b.difficulty.index),
      mark: 'easier',
    ),
    FigureRow(
      'As a first trek',
      a.beginnerFriendly ? 'With a guide' : 'No',
      b.beginnerFriendly ? 'With a guide' : 'No',
      better: a.beginnerFriendly == b.beginnerFriendly
          ? null
          : a.beginnerFriendly
          ? Side.a
          : Side.b,
      mark: 'easier',
    ),
    FigureRow(
      'Nights in season',
      night(a),
      night(b),
      better: a.days > 1 && b.days > 1 ? least(b.nightTempC, a.nightTempC) : null,
      mark: 'warmer',
    ),
    if (a.priceFromInr > 0 && b.priceFromInr > 0)
      FigureRow(
        'Price, from',
        Format.inr(a.priceFromInr),
        Format.inr(b.priceFromInr),
        better: least(a.priceFromInr, b.priceFromInr),
        mark: 'cheaper',
      ),
  ];
}

/// Which one, and why.
class Answer {
  const Answer(this.title, this.why, {this.pick});

  final String title, why;

  /// Null when there is nothing to choose between them, or neither can be done.
  final Side? pick;
}

/// The honest answer. Whether someone may go at all comes before how fit they
/// are, and that before the season. Without a fitness profile it can only say
/// which of the two is gentler.
Answer answerFor(
  Trek a,
  Trek b, {
  required int month,
  required HeightWords height,
  ReadinessScore? readyA,
  ReadinessScore? readyB,
}) {
  Trek of(Side side) => side == Side.a ? a : b;
  ReadinessScore? ready(Side side) => side == Side.a ? readyA : readyB;
  final shutA = shutNote(a) != null, shutB = shutNote(b) != null;

  if (shutA && shutB) {
    return Answer(
      'Neither, for now',
      '${a.name} is ${_shut(a)} and ${b.name} is ${_shut(b)}. '
          'Look again before you plan either of them.',
    );
  }

  if (shutA != shutB) {
    final pick = shutA ? Side.b : Side.a;
    final open = of(pick), shut = of(pick.other);
    final score = ready(pick);
    return Answer(
      'Plan on ${open.name} for now',
      [
        '${shut.name} is ${_shut(shut)}.',
        if (!open.isInSeason(month)) '${open.name} is best ${_when(open)}.',
        if (score != null && !score.isReady)
          'You score ${score.score} of 100 for it, so train for about '
              '${score.weeksToReady} weeks first.',
      ].join(' '),
      pick: pick,
    );
  }

  if (readyA == null || readyB == null) return _gentler(a, b, month: month, height: height);

  if (readyA.isReady && readyB.isReady) {
    final season = (a.isInSeason(month), b.isInSeason(month));
    return switch (season) {
      (true, false) || (false, true) => () {
        final pick = season.$1 ? Side.a : Side.b;
        return Answer(
          'You are ready for both',
          '${of(pick).name} is in season now. ${of(pick.other).name} is best '
              '${_when(of(pick.other))}.',
          pick: pick,
        );
      }(),
      _ => const Answer(
        'You are ready for both',
        'Neither asks more than you have shown, so go by the days you have and the place you '
            'want to see.',
      ),
    };
  }

  final pick = readyA.score >= readyB.score ? Side.a : Side.b;
  final best = ready(pick)!, rest = ready(pick.other)!;
  if (best.isReady) {
    final weakest = rest.parts.reduce((x, y) => y.score < x.score ? y : x);
    return Answer(
      '${of(pick).name} suits you today',
      'You score ${best.score} of 100 for it and ${rest.score} for ${of(pick.other).name}. '
          '${weakest.hint}',
      pick: pick,
    );
  }
  return Answer(
    '${of(pick).name} is the nearer goal',
    'You score ${best.score} of 100 for it, about ${best.weeksToReady} weeks of steady training '
        'away, and ${rest.score} for ${of(pick.other).name}.',
    pick: pick,
  );
}

Answer _gentler(Trek a, Trek b, {required int month, required HeightWords height}) {
  double strain(Trek trek) =>
      trek.difficulty.index + trek.high.altitudeM / 2000 + footHours(trek) / 15;
  final gap = strain(a) - strain(b);
  if (gap.abs() < .25) {
    return const Answer(
      'They ask about the same of you',
      'Go by the days you have and the place you want to see.',
    );
  }
  final pick = gap < 0 ? Side.a : Side.b;
  final (gentle, other) = pick == Side.a ? (a, b) : (b, a);
  final lower = other.high.altitudeM - gentle.high.altitudeM;
  final hours = footHours(other) - footHours(gentle);
  final why = [
    if (gentle.difficulty.index < other.difficulty.index)
      '${gentle.difficulty.label.toLowerCase()}, not ${other.difficulty.label.toLowerCase()}',
    if (lower >= 100) '${height(lower)} lower',
    if (hours >= 2) 'about $hours hours shorter on foot',
  ];
  return Answer(
    '${gentle.name} is the gentler one',
    [
      'It is ${_list(why)}.',
      if (!gentle.isInSeason(month)) 'Its best months are ${_months(gentle.bestMonths)}.',
    ].join(' '),
    pick: pick,
  );
}

String _shut(Trek trek) => trek.isClosed ? 'closed for now' : 'restricted right now';

String _when(Trek trek) => 'in ${_months(trek.bestMonths)}';

/// "Mar–May and Oct–Dec"
String _months(List<int> months) => _list(Format.monthList(months).split(', '));

String _list(List<String> parts) => parts.length < 2
    ? parts.join()
    : '${parts.take(parts.length - 1).join(', ')} and ${parts.last}';

/// The months both are at their best, in a sentence.
String sharedSeason(Trek a, Trek b) {
  final both = [
    for (final month in a.bestMonths)
      if (b.isInSeason(month)) month,
  ];
  return both.isEmpty
      ? 'No month is the best for both.'
      : 'Both are at their best in ${_months(both)}.';
}

/// The first two sentences of a long [note], and what comes after them. The
/// notes put what decides first.
(String lead, String rest) leadOf(String note) {
  final parts = note.split(RegExp(r'(?<=[.])\s+(?=[A-Z0-9])'));
  // A first sentence of a few words only makes sense with the next.
  final take = parts.first.length < 60 ? 2 : 1;
  return (parts.take(take).join(' '), parts.skip(take).join(' '));
}

/// Treks most like [trek], the closest first: about as high, as long and as
/// hard. Those that cannot be walked at the moment come last.
List<Trek> mostLike(Trek trek, Iterable<Trek> treks) {
  double off(Trek other) =>
      (trek.high.altitudeM - other.high.altitudeM).abs() / 700 +
      (trek.days - other.days).abs() / 2 +
      (trek.difficulty.index - other.difficulty.index).abs() +
      (trek.region == other.region ? 0 : .6) +
      (shutNote(other) == null ? 0 : 20);
  return [
    for (final other in treks)
      if (other.id != trek.id) other,
  ]..sort((x, y) => off(x).compareTo(off(y)));
}
