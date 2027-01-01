import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog/helplines_data.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// The part of India somebody may need help in.
class CallPlace {
  const CallPlace(this.state, {this.district, this.trek, this.why = ''});

  final String state;

  /// Null for the whole state.
  final String? district;

  /// The trek that led here, if one did.
  final Trek? trek;

  /// One line that says what this place has to do with the person.
  final String why;
}

/// Where the person is walking now, or will walk next. Nobody who is hurt
/// should have to look for their state in a list.
final callPlaceProvider = Provider<CallPlace?>((ref) {
  final today = ref.watch(todayProvider);
  CallPlace? at(String? trekId, String Function(Trek trek) why) {
    final trek = trekId == null ? null : ref.watch(trekByIdProvider(trekId));
    if (trek == null) return null;
    return CallPlace(trek.state, district: trek.district, trek: trek, why: why(trek));
  }

  String when(DateTime start, String what, String now) => switch (today.daysUntil(start)) {
    < 1 => now,
    1 => 'For $what, which starts tomorrow.',
    final days => 'For $what, in $days days.',
  };

  // A simulated walk happens on the sofa.
  final walking = ref.watch(
    myLiveTrekProvider.select((live) => live.isOn && !live.simulated ? live.trekId : null),
  );
  if (at(walking, (trek) => 'You are on ${trek.name} now.') case final place?) return place;

  if (ref.watch(nextTripProvider) case final trip?) {
    return at(
      trip.trek.id,
      (trek) => when(trip.batch.start, trek.name, 'You are on ${trek.name} now.'),
    );
  }
  // Leaders and organisers do not book: theirs is the next batch they run.
  final next = ref
      .watch(myBatchesProvider)
      .where((batch) => batch.status != BatchStatus.cancelled && today.daysUntil(batch.end) >= 0)
      .firstOrNull;
  if (next == null) return null;
  final leads = ref.watch(roleProvider) == Role.leader;
  return at(
    next.trekId,
    (trek) => leads
        ? when(next.start, trek.name, 'You are on ${trek.name} now.')
        : when(next.start, 'your batch on ${trek.name}', 'Your batch is on ${trek.name} now.'),
  );
});

/// The numbers for one place, sorted into the order a page shows them in.
///
/// 112 is left out: it has the top of the page to itself.
class CallBoard {
  const CallBoard({
    required this.quick,
    required this.local,
    required this.elsewhere,
    required this.india,
  });

  /// Ambulance, police and fire, in the order a trekker needs them.
  final List<Helpline> quick;

  /// What only works in this state.
  final List<Helpline> local;

  /// Control rooms of other districts in the same state.
  final int elsewhere;

  /// What works everywhere else in India too.
  final List<Helpline> india;

  static const _quick = ['Ambulance', 'Police', 'Fire'];

  factory CallBoard.of([CallPlace? place]) {
    final lines = [
      for (final line
          in place == null
              ? helplines.where((line) => line.states.isEmpty)
              : helplinesFor(helplines, place.state, district: place.district))
        if (line.number != '112') line,
    ];
    return CallBoard(
      quick: [for (final name in _quick) ...lines.where((line) => line.name == name).take(1)],
      local: [
        for (final line in lines)
          if (line.states.isNotEmpty && !_quick.contains(line.name)) line,
      ],
      elsewhere: place?.district == null
          ? 0
          : helplines
                .where(
                  (line) =>
                      line.states.contains(place!.state) &&
                      line.district != null &&
                      line.district != place.district,
                )
                .length,
      india: [
        for (final line in lines)
          if (line.states.isEmpty && !_quick.contains(line.name)) line,
      ],
    );
  }
}

/// Every state with numbers of its own, by name.
final List<String> callStates = {for (final line in helplines) ...line.states}.toList()..sort();

/// Places that match what somebody typed: states first, then treks, then
/// districts and the valleys a control room says it covers.
///
/// Typed in a hurry, so it is as forgiving as the search in Explore. What is on
/// the way to a trek counts when nothing is called that, and then the name that
/// comes closest.
List<CallPlace> findCallPlaces(String typed, Iterable<Trek> treks) {
  final query = foldSpelling(typed);
  bool has(String text) => foldSpelling(text).contains(query);
  String trekNames(String state) {
    final names = [
      for (final trek in treks)
        if (trek.state == state) trek.name,
    ];
    return names.length > 3
        ? '${names.take(3).join(', ')} and ${names.length - 3} more'
        : names.join(', ');
  }

  final states = [
    for (final state in callStates)
      if (query.isEmpty || has(state)) CallPlace(state, why: trekNames(state)),
  ];
  if (query.isEmpty) return states;

  final listed = treks.where((trek) => callStates.contains(trek.state));
  CallPlace near(Trek trek) => CallPlace(
    trek.state,
    district: trek.district,
    trek: trek,
    why: '${trek.district}, ${trek.state}',
  );
  final byTrek = [
    for (final trek in listed)
      if (trekIsCalled(trek, typed)) near(trek),
  ];
  final byDistrict = [
    for (final line in helplines)
      if (line.district case final district?
          when (has(district) || has(line.detail)) &&
              !byTrek.any((place) => place.district == district))
        CallPlace(
          line.states.first,
          district: district,
          why: [line.states.first, if (line.detail.startsWith('Covers')) line.detail].join('. '),
        ),
  ];
  final called = [...states, ...byTrek, ...byDistrict];
  if (called.isNotEmpty) return called;
  final onTheWay = [
    for (final trek in listed)
      if (trekAnswers(trek, typed)) near(trek),
  ];
  if (onTheWay.isNotEmpty) return onTheWay;
  return [if (nearestName(listed, typed) case final trek?) near(trek)];
}

/// When a line is answered, unless its own text already says so.
String? hoursOf(Helpline line) => line.allDay
    ? 'Day and night'
    : line.detail.contains('Hours:')
    ? null
    : 'Hours not confirmed';
