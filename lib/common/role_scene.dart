import '../core/scenery/scene_spec.dart';
import '../domain/role.dart';

/// The country each role looks out on.
extension RoleScene on Role {
  SceneSpec get scene => switch (this) {
    // First light over an easy meadow.
    Role.explorer => const SceneSpec(
      seed: 19,
      land: Landform.rolling,
      ground: Ground.meadow,
      flora: Flora.conifer,
      hour: 6.5,
      relief: .6,
      snowline: .8,
    ),
    // Camp below the summit.
    Role.member => const SceneSpec(
      seed: 11,
      land: Landform.alpine,
      ground: Ground.snow,
      flora: Flora.conifer,
      landmarks: {Landmark.tents, Landmark.prayerFlags},
      hour: 7.2,
      relief: .66,
      snowline: .85,
    ),
    // A pass in Ladakh, late in the day.
    Role.leader => const SceneSpec(
      seed: 8,
      land: Landform.canyon,
      ground: Ground.scree,
      landmarks: {Landmark.monastery, Landmark.prayerFlags},
      hour: 16.8,
      relief: .7,
      snowline: .3,
      rock: Rock.ochre,
    ),
    // The Sahyadri, green after rain.
    Role.organiser => const SceneSpec(
      seed: 14,
      land: Landform.mesa,
      ground: Ground.meadow,
      flora: Flora.broadleaf,
      air: Air.cloud,
      landmarks: {Landmark.fort},
      hour: 9.5,
      relief: .75,
      rock: Rock.basalt,
    ),
    // The whole range from high up, before dawn.
    Role.admin => const SceneSpec(
      seed: 27,
      land: Landform.alpine,
      ground: Ground.meadow,
      flora: Flora.rhododendron,
      landmarks: {Landmark.prayerFlags},
      hour: 5.7,
      relief: .85,
      snowline: .9,
    ),
  };
}
