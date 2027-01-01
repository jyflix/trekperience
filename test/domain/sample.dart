import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/domain/domain.dart';

/// Up 1,000 m over two camps, down 300 to a river, up 500 to the top.
const ridge = Trek(
  id: 'ridge',
  name: 'Test Ridge',
  devanagari: 'टेस्ट',
  region: TrekRegion.garhwal,
  state: 'Uttarakhand',
  district: 'Uttarkashi',
  base: GeoSpot(name: 'Start', altitudeM: 2000, lat: 31, lng: 78),
  high: GeoSpot(name: 'Top', altitudeM: 3200, lat: 31.1, lng: 78.1),
  days: 4,
  distanceKm: 20,
  difficulty: Difficulty.moderate,
  bestMonths: [4, 5, 10],
  avoidMonths: [7, 8],
  tagline: 'For tests',
  story: '',
  itinerary: [
    TrekDay(day: 1, title: 'Up', km: 4, hours: 4, fromM: 2000, toM: 2400),
    TrekDay(day: 2, title: 'Up again', km: 6, hours: 6, fromM: 2400, toM: 3000),
    TrekDay(day: 3, title: 'The top and back', km: 6, hours: 7, fromM: 3000, toM: 2700),
    TrekDay(day: 4, title: 'Down', km: 4, hours: 3, fromM: 2700, toM: 2000),
  ],
  waypoints: [
    Waypoint(name: 'Start', km: 0, altitudeM: 2000, kind: WaypointKind.village),
    Waypoint(name: 'First camp', km: 4, altitudeM: 2400, kind: WaypointKind.camp),
    Waypoint(name: 'High camp', km: 10, altitudeM: 3000, kind: WaypointKind.camp),
    Waypoint(name: 'River', km: 11, altitudeM: 2700, kind: WaypointKind.water),
    Waypoint(name: 'Top', km: 13, altitudeM: 3200, kind: WaypointKind.summit),
  ],
  nightTempC: -2,
  amsRisk: AmsRisk.low,
  priceFromInr: 8000,
  scene: SceneSpec(seed: 1, land: Landform.alpine, ground: Ground.meadow),
);

AppUser person({
  Experience experience = Experience.first,
  Fitness fitness = const Fitness(),
  Role role = Role.member,
}) => AppUser(
  id: 'u-test',
  name: 'Test Person',
  role: role,
  joined: DateTime(2025),
  experience: experience,
  fitness: fitness,
);

TrekLog walk(
  String id,
  DateTime startedAt, {
  Trek trek = ridge,
  String userId = 'u-test',
  double? km,
  int? maxAltitudeM,
  bool finished = true,
  bool simulated = false,
  bool viaLive = false,
  int? ascentM,
  Set<String> spotted = const {},
  String notes = '',
}) => TrekLog(
  id: id,
  userId: userId,
  trekId: trek.id,
  startedAt: startedAt,
  duration: const Duration(hours: 20),
  distanceKm: km ?? trek.distanceKm,
  ascentM: ascentM ?? trek.ascentM,
  maxAltitudeM: maxAltitudeM ?? trek.high.altitudeM,
  spotted: spotted,
  notes: notes,
  viaLive: viaLive,
  simulated: simulated,
  finished: finished,
);
