import '../../core/scenery/scene_spec.dart';
import '../../domain/domain.dart';
import 'match_rules.dart';

/// The country the answers so far describe.
///
/// The month changes the snow, the trees and the air. What someone hopes to
/// see changes the land itself, the last wish counting most; where they start
/// from does so only while nothing else has. The seed stays the same for the
/// same land, so a change of season happens to one place and not to a new one.
SceneSpec landFor({
  required int month,
  Set<Wish> wishes = const {},
  Legs? legs,
  Home? home,
  bool camp = false,
}) {
  final ritu = Ritu.of(month);
  final land = _land(wishes, home);
  final high = land == Landform.alpine;
  final winter = ritu == Ritu.hemant || ritu == Ritu.shishir;
  final snow = high && (winter || (wishes.contains(Wish.snow) && ritu == Ritu.vasant));
  final forest = wishes.contains(Wish.forest);
  return SceneSpec(
    seed: switch (land) {
      Landform.alpine => 23,
      Landform.rolling => 44,
      Landform.mesa => 31,
      Landform.canyon => 8,
      Landform.coast => 7,
      Landform.jungle => 131,
    },
    land: land,
    ground: switch (land) {
      Landform.coast => Ground.sand,
      _ when snow => Ground.snow,
      Landform.jungle => Ground.forestFloor,
      _ when forest => Ground.forestFloor,
      _ => Ground.meadow,
    },
    flora: switch (land) {
      Landform.coast => Flora.palm,
      Landform.alpine => switch (ritu) {
        _ when forest => Flora.conifer,
        Ritu.vasant => Flora.rhododendron,
        Ritu.varsha => Flora.blossom,
        _ => Flora.conifer,
      },
      _ => Flora.broadleaf,
    },
    air: switch (ritu) {
      Ritu.varsha => Air.rain,
      Ritu.shishir when wishes.contains(Wish.snow) && high => Air.snow,
      Ritu.hemant || Ritu.grishma => Air.clear,
      Ritu.vasant || Ritu.sharad || Ritu.shishir => Air.cloud,
    },
    rock: switch (land) {
      Landform.mesa => Rock.basalt,
      Landform.coast => Rock.laterite,
      _ => Rock.granite,
    },
    landmarks: {
      if (land == Landform.coast) Landmark.sea else if (wishes.contains(Wish.lakes)) Landmark.lake,
      if (land == Landform.mesa && wishes.contains(Wish.forts)) Landmark.fort,
      if (wishes.contains(Wish.culture)) ...[Landmark.temple, if (high) Landmark.prayerFlags],
      if (camp) Landmark.tents,
    },
    relief: switch (legs) {
      null => .6,
      Legs.still => .3,
      Legs.walks => .5,
      Legs.strong => .75,
      Legs.trekked => 1,
    },
    snowline: !high
        ? 0
        : switch (ritu) {
            Ritu.shishir => .95,
            Ritu.hemant => .85,
            Ritu.vasant => .75,
            Ritu.grishma => .5,
            Ritu.varsha => .3,
            Ritu.sharad => .6,
          },
  );
}

Landform _land(Set<Wish> wishes, Home? home) {
  for (final wish in wishes.toList().reversed) {
    switch (wish) {
      case Wish.sea:
        return Landform.coast;
      case Wish.forts:
        return Landform.mesa;
      case Wish.snow || Wish.lakes:
        return Landform.alpine;
      case Wish.forest || Wish.culture:
        break;
    }
  }
  return switch (home) {
    Home.west => Landform.mesa,
    Home.south => Landform.rolling,
    Home.east => Landform.jungle,
    Home.north || Home.anywhere || null => Landform.alpine,
  };
}

/// How close [land] stands: a day out keeps to the hill next door, and with
/// every day more the peaks move further away. By the sea there is nothing to
/// come closer to.
double closenessFor(int? days, Landform land) {
  final near = switch (days) {
    null => 1.3,
    <= 1 => 1.55,
    2 => 1.4,
    <= 5 => 1.18,
    <= 7 => 1.08,
    _ => 1.0,
  };
  return land == Landform.coast ? 1 + (near - 1) * .3 : near;
}
