import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The four things a leader needs to know before walking with someone. They can
/// be done in any order.
enum ReadyStep {
  about(
    'About you',
    'You',
    'Tell us about you',
    'Your name, city and highest night.',
    Icons.person_outline_rounded,
  ),
  contact(
    'Someone to call',
    'Contact',
    'Add someone to call',
    'Who to reach if something goes wrong.',
    Icons.call_outlined,
  ),
  health(
    'Your health',
    'Health',
    'Answer about your health',
    'Anything to know, and your blood group.',
    Icons.favorite_border_rounded,
  ),
  promise(
    'ID and a promise',
    'Promise',
    'Make the trail promise',
    'Which ID you carry, and two promises.',
    Icons.handshake_outlined,
  );

  const ReadyStep(this.title, this.short, this.action, this.what, this.icon);

  final String title;

  /// Under a stone on the road.
  final String short;

  /// On the button that opens it.
  final String action;

  /// What it asks for, while it is still open.
  final String what;
  final IconData icon;

  bool doneBy(AppUser me) {
    final ready = TrailReady.of(me);
    return switch (this) {
      about => ready.profile,
      contact => ready.emergency,
      health => ready.health,
      promise => ready.id,
    };
  }

  static Set<ReadyStep> allDoneBy(AppUser me) => {
    for (final step in values)
      if (step.doneBy(me)) step,
  };

  /// The first one still open, null when there is none.
  static ReadyStep? nextFor(AppUser me) => values.where((step) => !step.doneBy(me)).firstOrNull;
}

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
