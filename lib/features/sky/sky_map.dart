import '../../data/catalog/stars_data.dart';
import '../../domain/sky/star_map.dart';
import '../../domain/sky/whats_up.dart';

/// The unpacked star list. Made once, when the sky is first opened.
final starMap = StarMap.unpack(
  stars: packedStars,
  places: starPlaces,
  milkyWay: packedMilkyWay,
  along: milkyWayAlong,
  across: milkyWayAcross,
  reach: milkyWayReach,
);

final skyGuide = SkyGuide(starMap);
