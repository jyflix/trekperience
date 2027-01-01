import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'trek_filter.dart';

/// What to say when nothing matches, and the one button that helps.
typedef WayOut = ({String title, String message, String action, VoidCallback onAction});

/// Nothing matches: says what was asked for, which part of it is in the way,
/// and offers to let go of it.
WayOut wayOut(
  WidgetRef ref, {
  required List<Trek> treks,
  required TrekQuery query,
  required TrekDesk desk,
  required ValueChanged<TrekQuery> onQuery,
}) {
  final typed = query.text.trim();
  // Only a name nobody has is a slip; one that exists is hidden by a filter.
  final known = treks.any((trek) => matches(trek, TrekQuery(text: typed), desk));
  final near = known ? null : nearestName(treks, typed);
  if (near != null) {
    return (
      title: 'No trek by that name',
      message: 'Nothing matches “$typed”. Did you mean ${near.name}?',
      action: 'Show ${near.name}',
      onAction: () => onQuery(TrekQuery(text: near.name)),
    );
  }
  final title = query.count == 0 ? 'No trek by that name' : 'No trek has all of that';
  final wish = _wish(ref, query);
  return switch (loosen(treks, query, desk)) {
    (:final drop, query: final looser, :final count) => (
      title: title,
      message:
          'You asked for $wish. '
          '${_without(drop)} there ${count == 1 ? 'is' : 'are'} ${Format.plural(count, 'trek')}.',
      action: _letGo(drop),
      onAction: () => onQuery(looser),
    ),
    null => (
      title: title,
      message: 'You asked for $wish. Letting go of one thing is not enough here.',
      action: 'Clear everything',
      onAction: () => onQuery(const TrekQuery()),
    ),
  };
}

/// "January, easy, above 4,000 m"
String _wish(WidgetRef ref, TrekQuery query) {
  String or(Iterable<String> parts) => parts.join(' or ');
  return [
    for (final filter in query.asked)
      switch (filter) {
        TrekFilter.text => '“${query.text.trim()}”',
        TrekFilter.month => Format.month(query.month!),
        TrekFilter.stays => or(query.stays.map((band) => band.label)),
        TrekFilter.levels => or(query.levels.map((level) => level.label.toLowerCase())),
        TrekFilter.heights => or(query.heights.map((band) => heightWords(ref, band).toLowerCase())),
        TrekFilter.regions => or(query.regions.map((region) => region.label)),
        TrekFilter.firstTrek => 'a first trek',
        TrekFilter.withDates => 'dates available',
      },
  ].join(', ');
}

String _without(TrekFilter filter) => switch (filter) {
  TrekFilter.text => 'Without the search',
  TrekFilter.month => 'In other months',
  TrekFilter.stays => 'With more or fewer days',
  TrekFilter.levels => 'At other grades',
  TrekFilter.heights => 'At other heights',
  TrekFilter.regions => 'Elsewhere in India',
  TrekFilter.firstTrek => 'For people who have trekked before',
  TrekFilter.withDates => 'Without a date on sale',
};

String _letGo(TrekFilter filter) => switch (filter) {
  TrekFilter.text => 'Clear the search',
  TrekFilter.month => 'Any month',
  TrekFilter.stays => 'Any length',
  TrekFilter.levels => 'Any grade',
  TrekFilter.heights => 'Any height',
  TrekFilter.regions => 'Anywhere in India',
  TrekFilter.firstTrek => 'Not only first treks',
  TrekFilter.withDates => 'With or without dates',
};

/// "Above 4,000 m", in whichever unit this person uses.
String heightWords(WidgetRef ref, HeightBand band) => switch (band) {
  HeightBand.low => 'Below ${ref.altitude(band.to)}',
  HeightBand.middle =>
    '${Format.count(Format.altitudeValue(band.from, feet: ref.feet))} to ${ref.altitude(band.to)}',
  HeightBand.high => 'Above ${ref.altitude(band.from)}',
};
