import '../../core/scenery/scene_spec.dart';

/// How each trek in the catalogue looks, in its best season and at the hour
/// people remember it by. Designed by hand, unlike the facts beside it.
abstract final class Scenes {
  // Garhwal

  static const kedarkantha = SceneSpec(
    seed: 11,
    land: Landform.alpine,
    ground: Ground.snow,
    flora: Flora.conifer,
    landmarks: {Landmark.tents, Landmark.prayerFlags},
    hour: 6.6,
    relief: .62,
    snowline: .85,
  );

  static const valleyOfFlowers = SceneSpec(
    seed: 37,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.blossom,
    air: Air.cloud,
    rock: Rock.slate,
    landmarks: {Landmark.river},
    hour: 10.5,
    relief: .8,
    snowline: .3,
  );

  static const harKiDun = SceneSpec(
    seed: 61,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.conifer,
    landmarks: {Landmark.river, Landmark.tents},
    hour: 16.9,
    relief: .8,
    snowline: .8,
  );

  static const brahmatal = SceneSpec(
    seed: 29,
    land: Landform.alpine,
    ground: Ground.snow,
    flora: Flora.rhododendron,
    landmarks: {Landmark.lake},
    hour: 9,
    relief: .72,
    snowline: .9,
  );

  static const kuariPass = SceneSpec(
    seed: 41,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.rhododendron,
    landmarks: {Landmark.tents},
    hour: 17.9,
    relief: .9,
    snowline: .85,
  );

  static const dayaraBugyal = SceneSpec(
    seed: 19,
    land: Landform.rolling,
    ground: Ground.meadow,
    flora: Flora.conifer,
    landmarks: {Landmark.tents},
    hour: 17.3,
    relief: .6,
    snowline: .8,
  );

  // Himachal

  static const hamptaPass = SceneSpec(
    seed: 47,
    land: Landform.alpine,
    ground: Ground.scree,
    air: Air.cloud,
    rock: Rock.slate,
    landmarks: {Landmark.river, Landmark.tents},
    hour: 11,
    relief: .75,
    snowline: .5,
  );

  static const triund = SceneSpec(
    seed: 53,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.broadleaf,
    landmarks: {Landmark.prayerFlags},
    hour: 18.4,
    relief: .95,
    snowline: .55,
  );

  static const bhriguLake = SceneSpec(
    seed: 67,
    land: Landform.alpine,
    ground: Ground.meadow,
    air: Air.cloud,
    landmarks: {Landmark.lake},
    hour: 12,
    relief: .5,
    snowline: .6,
  );

  static const pinBhabaPass = SceneSpec(
    seed: 71,
    land: Landform.canyon,
    ground: Ground.scree,
    rock: Rock.slate,
    landmarks: {Landmark.tents},
    hour: 7.4,
    relief: .85,
    snowline: .6,
  );

  static const friendshipPeak = SceneSpec(
    seed: 83,
    land: Landform.alpine,
    ground: Ground.snow,
    landmarks: {Landmark.tents},
    hour: 4.9,
    relief: 1,
    snowline: 1,
  );

  // Kashmir and Ladakh

  static const kashmirGreatLakes = SceneSpec(
    seed: 23,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.blossom,
    rock: Rock.slate,
    landmarks: {Landmark.lake},
    hour: 10,
    relief: .7,
    snowline: .45,
  );

  static const tarsarMarsar = SceneSpec(
    seed: 89,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.conifer,
    air: Air.mist,
    landmarks: {Landmark.lake, Landmark.tents},
    hour: 6.9,
    relief: .6,
    snowline: .35,
  );

  static const chadar = SceneSpec(
    seed: 5,
    land: Landform.canyon,
    ground: Ground.ice,
    rock: Rock.ochre,
    landmarks: {Landmark.river},
    hour: 8.3,
    relief: .8,
    snowline: .45,
  );

  static const markhaValley = SceneSpec(
    seed: 8,
    land: Landform.canyon,
    ground: Ground.scree,
    rock: Rock.ochre,
    landmarks: {Landmark.monastery, Landmark.prayerFlags},
    hour: 16.6,
    relief: .7,
    snowline: .3,
  );

  // Sikkim, Darjeeling and the North-East

  static const goechala = SceneSpec(
    seed: 97,
    land: Landform.alpine,
    ground: Ground.scree,
    landmarks: {Landmark.lake, Landmark.prayerFlags},
    hour: 5.8,
    relief: 1,
    snowline: .95,
  );

  static const sandakphu = SceneSpec(
    seed: 27,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.rhododendron,
    landmarks: {Landmark.prayerFlags},
    hour: 5.9,
    relief: .8,
    snowline: .9,
  );

  static const dzukouValley = SceneSpec(
    seed: 44,
    land: Landform.rolling,
    ground: Ground.meadow,
    flora: Flora.bamboo,
    air: Air.mist,
    landmarks: {Landmark.river},
    hour: 7.2,
    relief: .7,
  );

  static const doubleDeckerRootBridge = SceneSpec(
    seed: 3,
    land: Landform.jungle,
    ground: Ground.forestFloor,
    flora: Flora.broadleaf,
    air: Air.mist,
    landmarks: {Landmark.rootBridge, Landmark.waterfall, Landmark.river},
    hour: 9,
    relief: .8,
  );

  // Aravalli and the islands

  static const guruShikhar = SceneSpec(
    seed: 101,
    land: Landform.rolling,
    ground: Ground.scree,
    flora: Flora.broadleaf,
    rock: Rock.ochre,
    landmarks: {Landmark.temple, Landmark.steps},
    hour: 17.8,
    relief: .5,
  );

  static const saddlePeak = SceneSpec(
    seed: 109,
    land: Landform.jungle,
    ground: Ground.sand,
    flora: Flora.palm,
    air: Air.cloud,
    hour: 9.5,
    relief: .75,
  );

  // Sahyadri

  static const kalsubai = SceneSpec(
    seed: 107,
    land: Landform.jungle,
    ground: Ground.meadow,
    flora: Flora.broadleaf,
    rock: Rock.basalt,
    landmarks: {Landmark.temple, Landmark.steps},
    hour: 6.4,
    relief: .95,
  );

  static const harishchandragad = SceneSpec(
    seed: 31,
    land: Landform.mesa,
    ground: Ground.meadow,
    flora: Flora.broadleaf,
    rock: Rock.basalt,
    landmarks: {Landmark.temple, Landmark.tents},
    hour: 18.1,
    relief: .85,
  );

  static const rajmachi = SceneSpec(
    seed: 14,
    land: Landform.mesa,
    ground: Ground.meadow,
    flora: Flora.broadleaf,
    rock: Rock.basalt,
    landmarks: {Landmark.fort},
    hour: 21.5,
    relief: .7,
  );

  static const hariharFort = SceneSpec(
    seed: 113,
    land: Landform.mesa,
    ground: Ground.scree,
    rock: Rock.basalt,
    landmarks: {Landmark.fort, Landmark.steps},
    hour: 9.5,
    relief: 1,
  );

  // Western Ghats

  static const kudremukh = SceneSpec(
    seed: 127,
    land: Landform.rolling,
    ground: Ground.meadow,
    flora: Flora.broadleaf,
    air: Air.cloud,
    landmarks: {Landmark.river},
    hour: 10.5,
    relief: .85,
  );

  static const kumaraParvatha = SceneSpec(
    seed: 131,
    land: Landform.jungle,
    ground: Ground.forestFloor,
    flora: Flora.broadleaf,
    landmarks: {Landmark.river},
    hour: 7.3,
    relief: .9,
  );

  static const gokarnaCoast = SceneSpec(
    seed: 7,
    land: Landform.coast,
    ground: Ground.sand,
    flora: Flora.palm,
    rock: Rock.laterite,
    landmarks: {Landmark.sea},
    hour: 18,
    relief: .7,
  );

  static const meesapulimala = SceneSpec(
    seed: 137,
    land: Landform.rolling,
    ground: Ground.meadow,
    flora: Flora.rhododendron,
    air: Air.cloud,
    landmarks: {Landmark.tents},
    hour: 6.2,
    relief: .8,
  );

  /// By trek id.
  static const all = {
    'kedarkantha': kedarkantha,
    'valley-of-flowers': valleyOfFlowers,
    'har-ki-dun': harKiDun,
    'brahmatal': brahmatal,
    'kuari-pass': kuariPass,
    'dayara-bugyal': dayaraBugyal,
    'hampta-pass': hamptaPass,
    'triund': triund,
    'bhrigu-lake': bhriguLake,
    'pin-bhaba-pass': pinBhabaPass,
    'friendship-peak': friendshipPeak,
    'kashmir-great-lakes': kashmirGreatLakes,
    'tarsar-marsar': tarsarMarsar,
    'chadar': chadar,
    'markha-valley': markhaValley,
    'goechala': goechala,
    'sandakphu': sandakphu,
    'dzukou-valley': dzukouValley,
    'double-decker-root-bridge': doubleDeckerRootBridge,
    'guru-shikhar': guruShikhar,
    'saddle-peak': saddlePeak,
    'kalsubai': kalsubai,
    'harishchandragad': harishchandragad,
    'rajmachi': rajmachi,
    'harihar-fort': hariharFort,
    'kudremukh': kudremukh,
    'kumara-parvatha': kumaraParvatha,
    'gokarna-coast': gokarnaCoast,
    'meesapulimala': meesapulimala,
  };
}
