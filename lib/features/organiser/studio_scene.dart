import 'dart:math' as math;

import '../../core/scenery/scene_spec.dart';
import '../../domain/domain.dart';
import 'studio_draft.dart';

/// States and the mountains they belong to. A state that is not here has no
/// region of its own in the app, and the organiser picks the closest.
const regionsByState = <String, List<TrekRegion>>{
  'Uttarakhand': [TrekRegion.garhwal, TrekRegion.kumaon],
  'Himachal Pradesh': [TrekRegion.himachal],
  'Jammu and Kashmir': [TrekRegion.kashmir],
  'Ladakh': [TrekRegion.ladakh],
  'Sikkim': [TrekRegion.sikkimDarjeeling],
  'West Bengal': [TrekRegion.sikkimDarjeeling],
  'Arunachal Pradesh': [TrekRegion.northeast],
  'Assam': [TrekRegion.northeast],
  'Meghalaya': [TrekRegion.northeast],
  'Nagaland': [TrekRegion.northeast],
  'Manipur': [TrekRegion.northeast],
  'Mizoram': [TrekRegion.northeast],
  'Tripura': [TrekRegion.northeast],
  'Maharashtra': [TrekRegion.sahyadri],
  'Goa': [TrekRegion.westernGhats, TrekRegion.sahyadri],
  'Karnataka': [TrekRegion.westernGhats],
  'Kerala': [TrekRegion.westernGhats],
  'Tamil Nadu': [TrekRegion.westernGhats],
  'Rajasthan': [TrekRegion.aravalli],
  'Gujarat': [TrekRegion.aravalli, TrekRegion.sahyadri],
  'Haryana': [TrekRegion.aravalli],
  'Delhi': [TrekRegion.aravalli],
  'Andaman and Nicobar Islands': [TrekRegion.islands],
  'Lakshadweep': [TrekRegion.islands],
};

/// Before anything is known there is only weather: bare hills in mist.
SceneSpec _unknown(int seed) => SceneSpec(
  seed: seed,
  land: Landform.rolling,
  ground: Ground.scree,
  air: Air.mist,
  rock: Rock.slate,
  hour: 6.2,
  relief: .35,
);

/// The world that follows from what has been written so far. The region brings
/// the land and its rock, the heights how tall the peaks stand and how much
/// snow they carry, the months the season on the ground, the nights the tents.
SceneSpec sceneFrom(StudioDraft draft) {
  final region = draft.region;
  if (region == null) return _unknown(draft.seed);
  final base = draft.baseAltitudeM;
  final high = draft.highest?.altitudeM ?? base ?? (region.isHimalayan ? 3000 : 900);
  final month = draft.best.isEmpty ? null : _heart(draft.best);
  final himalayan = region.isHimalayan;
  final winter = himalayan && month != null && (month == 12 || month <= 3);
  final rains = month != null && month >= 6 && month <= 9;
  final spring = month == 3 || month == 4 || month == 5;

  final land = switch (region) {
    TrekRegion.ladakh => Landform.canyon,
    TrekRegion.northeast => high > 2000 ? Landform.rolling : Landform.jungle,
    TrekRegion.sahyadri => Landform.mesa,
    TrekRegion.westernGhats => high < 250 ? Landform.coast : Landform.rolling,
    TrekRegion.aravalli => Landform.rolling,
    TrekRegion.islands => high < 250 ? Landform.coast : Landform.jungle,
    _ => Landform.alpine,
  };
  final ground = switch (land) {
    Landform.coast => Ground.sand,
    Landform.jungle => Ground.forestFloor,
    Landform.canyon => Ground.scree,
    _ when winter && high > 2400 => Ground.snow,
    _ when high > 4200 => Ground.scree,
    _ when region == TrekRegion.aravalli => Ground.scree,
    _ => Ground.meadow,
  };
  final flora = switch (region) {
    TrekRegion.ladakh => Flora.none,
    TrekRegion.islands => Flora.palm,
    TrekRegion.northeast => high > 2000 ? Flora.bamboo : Flora.broadleaf,
    _ when land == Landform.coast => Flora.palm,
    _ when !himalayan => Flora.broadleaf,
    _ when high > 4200 => Flora.none,
    _ when rains => Flora.blossom,
    _ when spring => Flora.rhododendron,
    _ => Flora.conifer,
  };
  // In steps, so that a height being typed does not shake the mountains.
  final tall = ((high - (himalayan ? 2000 : 0)) / (himalayan ? 3500 : 1800)).clamp(0.0, 1.0);
  return SceneSpec(
    seed: draft.seed,
    land: land,
    ground: ground,
    flora: flora,
    air: rains && !himalayan ? Air.mist : (rains ? Air.cloud : Air.clear),
    rock: switch (region) {
      TrekRegion.ladakh || TrekRegion.aravalli => Rock.ochre,
      TrekRegion.sahyadri => Rock.basalt,
      _ when land == Landform.coast => Rock.laterite,
      _ => Rock.granite,
    },
    landmarks: {
      if (land == Landform.coast) Landmark.sea,
      if (draft.days.length > 1 && draft.nights.isNotEmpty) Landmark.tents,
      if (draft.route.any((point) => point.kind == WaypointKind.lake)) Landmark.lake,
      if (draft.route.any((point) => point.kind == WaypointKind.fort)) Landmark.fort,
      if (draft.route.any((point) => point.kind == WaypointKind.pass) && himalayan)
        Landmark.prayerFlags,
    },
    hour: 7.5,
    relief: ((.5 + tall * .5) * 10).round() / 10,
    snowline: himalayan && high > 2800
        ? ((.3 + tall * .4 + (winter ? .3 : 0)).clamp(0, 1) * 10).round() / 10
        : 0,
  );
}

/// The month in the middle of the longest run of good ones.
int _heart(Set<int> months) {
  var start = 0, length = 0;
  for (final month in months) {
    var run = 0;
    while (run < 12 && months.contains((month - 1 + run) % 12 + 1)) {
      run++;
    }
    if (run > length) (start, length) = (month, run);
  }
  return (start - 1 + (length - 1) ~/ 2) % 12 + 1;
}

/// What can grow, lie and stand on each kind of land, so that the dice never
/// put palms under a glacier.
const _possible =
    <
      Landform,
      ({List<Ground> ground, List<Flora> flora, List<Rock> rock, List<Landmark> landmarks})
    >{
      Landform.alpine: (
        ground: [Ground.snow, Ground.meadow, Ground.scree],
        flora: [Flora.conifer, Flora.rhododendron, Flora.blossom, Flora.none],
        rock: [Rock.granite, Rock.slate],
        landmarks: [Landmark.lake, Landmark.river, Landmark.tents, Landmark.prayerFlags],
      ),
      Landform.rolling: (
        ground: [Ground.meadow, Ground.scree],
        flora: [Flora.broadleaf, Flora.rhododendron, Flora.bamboo, Flora.conifer],
        rock: [Rock.granite, Rock.ochre, Rock.laterite],
        landmarks: [Landmark.river, Landmark.tents, Landmark.temple, Landmark.steps],
      ),
      Landform.mesa: (
        ground: [Ground.meadow, Ground.scree, Ground.forestFloor],
        flora: [Flora.broadleaf, Flora.blossom, Flora.none],
        rock: [Rock.basalt, Rock.laterite],
        landmarks: [Landmark.fort, Landmark.temple, Landmark.steps, Landmark.waterfall],
      ),
      Landform.canyon: (
        ground: [Ground.scree, Ground.ice, Ground.snow],
        flora: [Flora.none],
        rock: [Rock.ochre, Rock.slate],
        landmarks: [Landmark.monastery, Landmark.prayerFlags, Landmark.river, Landmark.tents],
      ),
      Landform.coast: (
        ground: [Ground.sand, Ground.meadow],
        flora: [Flora.palm, Flora.broadleaf],
        rock: [Rock.laterite, Rock.basalt],
        landmarks: [Landmark.fort, Landmark.temple, Landmark.tents],
      ),
      Landform.jungle: (
        ground: [Ground.forestFloor, Ground.meadow],
        flora: [Flora.broadleaf, Flora.bamboo, Flora.palm],
        rock: [Rock.granite, Rock.laterite],
        landmarks: [Landmark.river, Landmark.waterfall, Landmark.rootBridge, Landmark.steps],
      ),
    };

/// Another world on the same land.
SceneSpec rollScene(SceneSpec from, math.Random dice) {
  T one<T>(List<T> of) => of[dice.nextInt(of.length)];
  final can = _possible[from.land]!;
  final ground = one(can.ground);
  final cold = ground == Ground.snow || ground == Ground.ice;
  final snowy = from.land == Landform.alpine || from.land == Landform.canyon;
  return from.copyWith(
    seed: 1 + dice.nextInt(900),
    ground: ground,
    flora: one(can.flora),
    rock: one(can.rock),
    air: one(cold ? [Air.clear, Air.cloud, Air.snow] : [Air.clear, Air.cloud, Air.mist]),
    landmarks: {
      if (from.land == Landform.coast) Landmark.sea,
      for (final mark in can.landmarks)
        if (dice.nextDouble() < .38) mark,
    },
    hour: one(const [5.9, 6.6, 7.5, 9.0, 11.5, 16.4, 17.6, 18.3]),
    relief: (4 + dice.nextInt(7)) / 10,
    snowline: !snowy ? 0 : (cold ? 7 + dice.nextInt(4) : 2 + dice.nextInt(6)) / 10,
  );
}
