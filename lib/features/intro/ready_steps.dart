import '../../common/ready_steps.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

export '../../common/ready_steps.dart';

/// The words of the trail promise. Made once, by sliding.
const trailPromise = [
  'I carry my rubbish back.',
  'When the leader says turn around, I turn around.',
];

/// What [me] has answered at [step], or what is missing. [height] writes an
/// altitude in the unit the reader uses.
String readyDetail(ReadyStep step, AppUser me, {required String Function(num) height}) {
  if (!step.doneBy(me)) {
    final missing = [
      if (me.name.trim().isEmpty) 'your name',
      if (me.phone.trim().isEmpty) 'your mobile number',
      if (me.city.trim().isEmpty) 'your city',
    ];
    return step == ReadyStep.about && missing.length < 3
        ? 'Only ${missing.join(' and ')} ${missing.length == 1 ? 'is' : 'are'} missing.'
        : step.what;
  }
  final slept = me.fitness.highestSleptM;
  return switch (step) {
    ReadyStep.about => [
      '${me.name}, ${me.city}',
      me.experience.label + (slept > 0 ? ', slept up to ${height(slept)}' : ''),
    ].join('\n'),
    ReadyStep.contact => [
      [
        me.emergency!.name,
        if (me.emergency!.relation.isNotEmpty) me.emergency!.relation.toLowerCase(),
      ].join(', '),
      me.emergency!.phone,
    ].join('\n'),
    ReadyStep.health => [
      me.healthNote.trim().isEmpty ? 'Nothing to declare' : me.healthNote.trim(),
      if (me.bloodGroup case final blood?) 'Blood group $blood',
    ].join('\n'),
    ReadyStep.promise => [
      'You carry your ${me.idProof}.',
      if (me.promisedOn case final day?)
        'You made the promise on ${Format.date(day)}.'
      else
        'The promise is made.',
    ].join('\n'),
  };
}

/// What the button to [step] says to [me].
String readyAction(ReadyStep step, AppUser me) =>
    step == ReadyStep.about && me.phone.trim().isEmpty && me.city.trim().isNotEmpty
    ? 'Add your mobile number'
    : step.action;

/// "Two steps to go", for titles.
String stepsToGo(int done) => switch (ReadyStep.values.length - done) {
  0 => 'All four steps done',
  1 => 'One step to go',
  final left => '${const ['Two', 'Three', 'Four'][left - 2]} steps to go',
};

/// A place to compare a height with: the name of a village or camp from the
/// catalogue that lies close to [metres]. Few people know the height of a place
/// by its number. Null when nothing is near.
({String name, int metres})? placeNear(int metres, List<Trek> treks) {
  ({String name, int metres})? best;
  for (final trek in treks) {
    final places = [
      (name: trek.base.name, metres: trek.base.altitudeM),
      for (final waypoint in trek.waypoints)
        if (waypoint.kind == WaypointKind.village || waypoint.kind == WaypointKind.camp)
          (name: waypoint.name, metres: waypoint.altitudeM),
    ];
    for (final place in places) {
      final off = (place.metres - metres).abs();
      if (off <= 150 && (best == null || off < (best.metres - metres).abs())) best = place;
    }
  }
  return best;
}

/// "29 May 2026" from the day a trek was last checked, null when unknown.
String? checkedOn(Trek trek) {
  final day = DateTime.tryParse(trek.checkedOn);
  return day == null ? null : Format.date(day);
}
