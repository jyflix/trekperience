import 'package:flutter/foundation.dart';

import '../../core/util/format.dart';
import '../../data/store/studio_draft.dart';
import '../../domain/domain.dart';
import '../../domain/studio/studio_scene.dart';

/// Something that is missing or cannot be, and the page it is put right on.
@immutable
class StudioGap {
  const StudioGap(this.step, this.words, {this.day});

  final StudioStep step;
  final String words;

  /// The key of the day it is about.
  final int? day;
}

/// The highest ground in India that anyone could list. Kangchenjunga.
const _topOfIndia = 8586;

/// Nobody keeps this up on a mountain path with a rucksack.
const _fastestKmh = 6.0;

/// Everything that stands between a draft and the admin's desk, in the order
/// of the pages.
List<StudioGap> gapsIn(StudioDraft draft) => [
  ..._where(draft),
  ..._walk(draft),
  if (draft.best.isEmpty)
    const StudioGap(StudioStep.months, 'Mark at least one month that is good.'),
  ..._safety(draft),
  if (draft.tagline.trim().isEmpty) const StudioGap(StudioStep.words, 'Say in one line why to go.'),
  if (draft.story.trim().length < 40)
    const StudioGap(StudioStep.words, 'Tell the trek in a few sentences.'),
  if ((draft.priceInr ?? 0) <= 0)
    const StudioGap(StudioStep.send, 'Set what it costs from, for one person.'),
];

List<StudioGap> _where(StudioDraft draft) {
  StudioGap gap(String words) => StudioGap(StudioStep.where, words);
  return [
    if (draft.name.trim().isEmpty) gap('Give the trek a name.'),
    if (draft.state.isEmpty) gap('Pick the state on the map.'),
    if (draft.state.isNotEmpty && draft.region == null) gap('Pick the mountains it belongs to.'),
    if (draft.district.trim().isEmpty) gap('Add the district. Rescue is organised by district.'),
    if (draft.baseName.trim().isEmpty) gap('Name the trailhead.'),
    if (draft.baseAltitudeM == null)
      gap('Add the height of the trailhead.')
    else if (!_isHeight(draft.baseAltitudeM!))
      gap('The trailhead cannot be at ${Format.altitude(draft.baseAltitudeM!)}.'),
    if (draft.baseAt == null) gap('Mark the trailhead on the map.'),
  ];
}

bool _isHeight(int metres) => metres >= 0 && metres <= _topOfIndia;

List<StudioGap> _walk(StudioDraft draft) {
  final gaps = <StudioGap>[];
  if (draft.days.every((day) => day.byRoad)) {
    return const [StudioGap(StudioStep.walk, 'Every day is by road. Add a day on foot.')];
  }
  for (final (i, day) in draft.days.indexed) {
    if (day.byRoad) continue;
    void gap(String words) =>
        gaps.add(StudioGap(StudioStep.walk, 'Day ${i + 1} $words', day: day.key));
    final km = day.km ?? 0, hours = day.hours ?? 0;
    if (day.place.trim().isEmpty) gap('has no place where it ends.');
    if (km <= 0) gap('has no distance. If it is a drive, say so.');
    if (hours <= 0) gap('has no hours.');
    if (km > 0 && hours > 0 && km / hours > _fastestKmh) {
      gap('covers ${Format.km(km)} in ${_hours(hours)}. Nobody walks that fast.');
    }
    if (hours > 18) gap('is ${_hours(hours)} long. Split it in two.');
    if (day.altitudeM == null) {
      gap('has no height where it ends.');
    } else if (!_isHeight(day.altitudeM!)) {
      gap('cannot end at ${Format.altitude(day.altitudeM!)}.');
    }
    if (day.top case final top?) {
      final name = top.name.trim();
      final called = name.isEmpty ? 'its high point' : name;
      final start = draft.startOf(i).altitudeM;
      if (name.isEmpty) gap('goes over a high point without a name.');
      if (top.altitudeM == null) {
        gap('needs the height of $called.');
      } else if (!_isHeight(top.altitudeM!)) {
        gap('cannot go up to ${Format.altitude(top.altitudeM!)}.');
      } else if ((start != null && top.altitudeM! <= start) ||
          (day.altitudeM != null && top.altitudeM! <= day.altitudeM!)) {
        gap('has $called at ${Format.altitude(top.altitudeM!)}, below where it starts or ends.');
      }
    }
  }
  return gaps;
}

String _hours(double hours) => Format.duration(Duration(minutes: (hours * 60).round()));

List<StudioGap> _safety(StudioDraft draft) {
  StudioGap gap(String words) => StudioGap(StudioStep.safety, words);
  return [
    if (draft.access == Access.permitOnly && draft.permits.isEmpty)
      gap('It needs a permit. Say which, and where people get it.'),
    if (draft.access == Access.restricted && draft.accessNote.trim().isEmpty)
      gap('Say what is restricted, and by whom.'),
    if (draft.safetyNote.trim().isEmpty) gap('Say what goes wrong here, and what to do about it.'),
    if (draft.sources.trim().isEmpty) gap('Say where these facts come from.'),
    if (draft.checkedOn == null) gap('Say on which day you checked them.'),
  ];
}

/// Nights that climb faster than the app's own advice allows. Not a reason to
/// refuse the trek, but a reason to think again.
List<({int night, int gainM})> steepNights(StudioDraft draft) {
  final nights = draft.nights;
  return [
    for (var i = 1; i < nights.length; i++)
      if (nights[i] > 3000 && nights[i] - nights[i - 1] > 500)
        (night: i + 1, gainM: nights[i] - nights[i - 1]),
  ];
}

/// Why the altitude risk is what it is.
String amsInWords(StudioDraft draft, String Function(num metres) altitude) {
  final nights = draft.nights;
  final high = draft.highest;
  if (high == null) return 'Worked out from the heights of the walk, once they are there.';
  if (nights.isEmpty) {
    return 'You sleep at home, and the highest point is ${altitude(high.altitudeM)}.';
  }
  final top = nights.reduce((a, b) => a > b ? a : b);
  return 'Worked out from the highest night, at ${altitude(top)}. The treks that are already '
      'in the app are marked the same way.';
}

/// The mountains a state can belong to. All of them when the app knows none.
List<TrekRegion> regionsFor(String state) => regionsByState[state] ?? TrekRegion.values;
