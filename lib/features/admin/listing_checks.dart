import 'dart:math' as math;

import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// Things in a new listing that an admin should ask about before members see
/// it: what was left out, and numbers that do not agree with each other.
///
/// Empty means only that nothing stood out. It says nothing about the trail.
List<String> listingChecks(Trek trek) {
  final walked = trek.itinerary.fold(0.0, (sum, day) => sum + day.km);
  final top = trek.waypoints.fold(0, (high, point) => math.max(high, point.altitudeM));
  return [
    if (trek.sources.isEmpty && trek.checkedOn.isEmpty)
      'No sources, and no date on which the facts were checked.'
    else if (trek.sources.isEmpty)
      'No sources for the facts.'
    else if (trek.checkedOn.isEmpty)
      'No date on which the facts were checked.',
    if (trek.itinerary.length != trek.days)
      'The plan has ${Format.days(trek.itinerary.length)}, the listing says '
          '${Format.days(trek.days)}.',
    if (trek.itinerary.isNotEmpty && (walked - trek.distanceKm).abs() > 1)
      'The days add up to ${Format.km(walked)}, the listing says ${Format.km(trek.distanceKm)}.',
    if (top > trek.high.altitudeM)
      'The route climbs to ${Format.altitude(top)}, higher than the highest point given.',
    if (trek.amsRisk == AmsRisk.none && trek.high.altitudeM >= 2500)
      'It goes to ${Format.altitude(trek.high.altitudeM)} and altitude risk is given as none.',
    for (final (day, gain) in _jumps(trek))
      'Night $day is ${Format.altitude(gain)} higher than the one before. '
          'Above 3,000 m the rule is 500 m a night.',
    if (trek.access == Access.permitOnly && trek.permits.isEmpty)
      'It needs a permit, but none is named.',
    if (trek.safetyNote.trim().isEmpty) 'No safety note.',
    if (trek.avoidMonths.isEmpty && trek.bestMonths.length < 12)
      'No months to avoid. Ask about the rains and the snow.',
    if (trek.high.altitudeM == trek.base.altitudeM)
      'The start is the highest point, so the whole walk goes down.',
  ];
}

/// Nights that break the acclimatisation rule. Only the climb above 3,000 m
/// counts, and the last day ends on the way home.
Iterable<(int night, int gain)> _jumps(Trek trek) sync* {
  for (var i = 1; i < trek.itinerary.length - 1; i++) {
    final before = trek.itinerary[i - 1].toM, here = trek.itinerary[i].toM;
    if (here - math.max(before, 3000) > 500) yield (trek.itinerary[i].day, here - before);
  }
}
