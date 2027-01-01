import 'dart:math';

import '../../domain/domain.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';

/// How the group that is out today is doing.
///
/// One of them is unwell. High up that is the altitude until shown otherwise;
/// lower down it is a bad stomach, which scores no headache and so no altitude
/// sickness, but still deserves a second look.
class TrailHealth {
  TrailHealth(this._when, this._batch, this._trek) : _hour = (_when.now.hour - 3).clamp(8, 15);

  static const patient = Cast.harpreet;

  final Moments _when;
  final Batch _batch;
  final Trek _trek;

  /// When they stopped today for the second round of checks.
  final int _hour;

  /// Well on the way from the first camp to the second.
  int get _stopAltitude => (_trek.campAltitudeOn(1) + 2 * _trek.campAltitudeOn(2)) ~/ 3;

  bool get isAltitude => _stopAltitude >= 2500;

  /// Just after the second round, in order with it.
  DateTime soonAfter(int minutes) => _when.at(0, _hour, 30 + minutes);

  /// Stanzin's round last evening and the one today, for everyone who has been
  /// checked in. Newest first.
  List<HealthReading> readings(List<Booking> bookings) {
    final walkers = _walkers(bookings);
    final dice = Dice('health');
    return [
      for (final (index, (:person, isPatient: _)) in walkers.indexed)
        _well(
          dice,
          'hr-1-${index + 1}',
          person,
          _trek.campAltitudeOn(1),
          _when.at(1, 18, 5 + 3 * index),
        ),
      for (final (index, (:person, :isPatient)) in walkers.indexed)
        (isPatient ? _unwell : _well)(
          dice,
          'hr-2-${index + 1}',
          person,
          _stopAltitude,
          _when.at(0, _hour, 3 * index),
        ),
    ].reversed.toList();
  }

  /// Who is unwell.
  List<Participant> patients(List<Booking> bookings) => [
    for (final (:person, :isPatient) in _walkers(bookings))
      if (isPatient) person,
  ];

  /// Everyone in at camp last evening, before the round.
  List<Headcount> headcounts(List<Booking> bookings) => [
    Headcount(
      id: 'hc-1',
      batchId: _batch.id,
      at: _when.at(1, 17, 40),
      byId: DemoAccounts.leader,
      total: _walkers(bookings).length,
    ),
  ];

  List<({Participant person, bool isPatient})> _walkers(List<Booking> bookings) => [
    for (final booking in bookings)
      if (booking.batchId == _batch.id)
        for (final person in booking.people)
          if (booking.checkedInIds.contains(person.id))
            (person: person, isPatient: booking.userId == patient),
  ];

  HealthReading _well(Dice dice, String id, Participant person, int altitude, DateTime at) =>
      _reading(
        id,
        person,
        altitude,
        at,
        spo2: _usualOxygen(altitude) + dice.between(-1, 1),
        pulse: dice.between(70, 96),
        score: LakeLouise(fatigue: dice.between(0, 1)),
      );

  HealthReading _unwell(Dice dice, String id, Participant person, int altitude, DateTime at) =>
      isAltitude
      ? _reading(
          id,
          person,
          altitude,
          at,
          spo2: _usualOxygen(altitude) - 7,
          pulse: 104,
          score: const LakeLouise(headache: 2, stomach: 1, fatigue: 1),
          note:
              'Headache since last night, left half of dinner. Staying at this '
              'height for now.',
        )
      : _reading(
          id,
          person,
          altitude,
          at,
          spo2: _usualOxygen(altitude),
          pulse: 116,
          score: const LakeLouise(stomach: 2, fatigue: 1),
          note:
              'Bad stomach since last night, hardly any water in. Salt and '
              'sugar water, no bag today.',
        );

  /// About 97% near sea level, falling by 4 or 5 points a kilometre above
  /// 1,500 m. Kept clear of the line where a reading raises a flag.
  static int _usualOxygen(int altitude) =>
      max(altitude < 2500 ? 92 : 83, (97 - max(0, altitude - 1500) * 4.5 / 1000).round());

  HealthReading _reading(
    String id,
    Participant person,
    int altitude,
    DateTime at, {
    required int spo2,
    required int pulse,
    required LakeLouise score,
    String note = '',
  }) => HealthReading(
    id: id,
    batchId: _batch.id,
    participantId: person.id,
    participantName: person.name,
    spo2: spo2,
    pulse: pulse,
    score: score,
    altitudeM: altitude,
    at: at,
    byId: DemoAccounts.leader,
    note: note,
  );
}
