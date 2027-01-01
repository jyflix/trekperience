import '../../core/scenery/scene_spec.dart';
import '../../domain/domain.dart';
import 'people.dart';

/// Treks that organisers have sent in and no admin has looked at yet. Meera's
/// comes first. Any that the catalogue already has is left out.
List<Trek> seedDrafts(List<Trek> catalog) {
  final known = {for (final trek in catalog) trek.id};
  return [
    for (final draft in _drafts)
      if (!known.contains(draft.id)) draft,
  ];
}

const _drafts = [
  Trek(
    id: 'phulara-ridge',
    name: 'Phulara Ridge',
    devanagari: 'फुलारा रिज',
    region: TrekRegion.garhwal,
    state: 'Uttarakhand',
    district: 'Uttarkashi',
    base: GeoSpot(name: 'Sankri', altitudeM: 1950, lat: 31.078, lng: 78.184),
    high: GeoSpot(name: 'Phulara Ridge', altitudeM: 3690, lat: 31.115, lng: 78.222),
    days: 5,
    distanceKm: 23,
    difficulty: Difficulty.moderate,
    bestMonths: [5, 6, 9, 10, 11],
    avoidMonths: [1, 2, 7, 8],
    tagline: 'A whole day along the top, not just a moment',
    story:
        'Most treks give you a ridge for an hour. This one stays on it for most '
        'of a day, with Swargarohini on one side and Kedarkantha on the other.',
    highlights: [
      'Six kilometres of ridge in one day',
      'Forest camp at Sikolta',
      'Quiet side of the Tons valley',
    ],
    itinerary: [
      TrekDay(
        day: 1,
        title: 'Dehradun to Sankri',
        km: 0,
        hours: 0,
        fromM: 1950,
        toM: 1950,
        note: 'By road, about nine hours.',
      ),
      TrekDay(
        day: 2,
        title: 'Sankri to Sikolta',
        km: 4.5,
        hours: 5,
        fromM: 1950,
        toM: 2770,
        note: 'Steep forest path from the start.',
      ),
      TrekDay(
        day: 3,
        title: 'Sikolta to Bhoja Dadi',
        km: 3.5,
        hours: 4,
        fromM: 2770,
        toM: 3320,
        note: 'Out of the trees after two hours.',
      ),
      TrekDay(
        day: 4,
        title: 'Along the ridge to Pushtara',
        km: 6.5,
        hours: 6,
        fromM: 3320,
        toM: 3430,
        note: 'No shelter on top. Turn back if a storm builds.',
      ),
      TrekDay(
        day: 5,
        title: 'Pushtara to Taluka',
        km: 8.5,
        hours: 5,
        fromM: 3430,
        toM: 2110,
        note: 'Down through meadows and forest to the road.',
      ),
    ],
    waypoints: [
      Waypoint(name: 'Sankri', km: 0, altitudeM: 1950, kind: WaypointKind.village),
      Waypoint(name: 'Sikolta', km: 4.5, altitudeM: 2770, kind: WaypointKind.camp),
      Waypoint(name: 'Bhoja Dadi', km: 8, altitudeM: 3320, kind: WaypointKind.camp),
      Waypoint(name: 'Phulara Ridge', km: 11.5, altitudeM: 3690, kind: WaypointKind.viewpoint),
      Waypoint(name: 'Pushtara', km: 14.5, altitudeM: 3430, kind: WaypointKind.meadow),
      Waypoint(name: 'Taluka', km: 23, altitudeM: 2110, kind: WaypointKind.village),
    ],
    permits: [
      Permit(
        name: 'Govind Pashu Vihar entry',
        where: 'Forest check post, Naitwar',
        note: 'We arrange it. Trekkers carry their original ID.',
      ),
    ],
    flora: ['Brown oak', 'Maple', 'Rhododendron'],
    fauna: ['Himalayan monal', 'Langur'],
    gettingThere:
        'Dehradun is the nearest railhead and airport. Sankri is about 190 km '
        'on by road.',
    signal: 'Weak in Sankri, none on the trail.',
    water: 'Springs at both camps. Nothing on the ridge.',
    nightTempC: 0,
    amsRisk: AmsRisk.moderate,
    safetyNote: 'The ridge is open to lightning. Be off it by early afternoon.',
    access: Access.permitOnly,
    priceFromInr: 9800,
    scene: SceneSpec(
      seed: 83,
      land: Landform.alpine,
      ground: Ground.meadow,
      flora: Flora.rhododendron,
      air: Air.cloud,
      landmarks: {Landmark.tents},
      hour: 16.5,
      relief: .7,
      snowline: .45,
    ),
    status: TrekStatus.inReview,
    organiserId: DemoAccounts.organiser,
  ),
  Trek(
    id: 'andharban',
    name: 'Andharban',
    devanagari: 'अंधारबन',
    region: TrekRegion.sahyadri,
    state: 'Maharashtra',
    district: 'Pune',
    base: GeoSpot(name: 'Pimpri', altitudeM: 640, lat: 18.411, lng: 73.428),
    high: GeoSpot(name: 'Pimpri', altitudeM: 640, lat: 18.411, lng: 73.428),
    days: 1,
    distanceKm: 13,
    difficulty: Difficulty.easy,
    bestMonths: [9, 10, 11, 12],
    avoidMonths: [4, 5],
    tagline: 'Down through a forest too thick for noon',
    story:
        'The name means dark forest. You start at the top and walk down all '
        'day, under trees that keep the sun out, until the valley opens above '
        'Bhira.',
    highlights: [
      'Shade for most of the day',
      'The Kundalika valley from the edge',
      'Downhill almost all the way',
    ],
    itinerary: [
      TrekDay(
        day: 1,
        title: 'Pimpri to Bhira',
        km: 13,
        hours: 6,
        fromM: 640,
        toM: 100,
        note: 'The last hour is open and hot. Save a litre of water for it.',
      ),
    ],
    waypoints: [
      Waypoint(name: 'Pimpri', km: 0, altitudeM: 640, kind: WaypointKind.village),
      Waypoint(name: 'Kundalika viewpoint', km: 2, altitudeM: 620, kind: WaypointKind.viewpoint),
      Waypoint(name: 'Second stream', km: 5, altitudeM: 540, kind: WaypointKind.water),
      Waypoint(name: 'Hirdi', km: 8, altitudeM: 450, kind: WaypointKind.village),
      Waypoint(name: 'Nagshet slope', km: 11, altitudeM: 230, kind: WaypointKind.viewpoint),
      Waypoint(name: 'Bhira', km: 13, altitudeM: 100, kind: WaypointKind.village),
    ],
    permits: [
      Permit(
        name: 'Forest entry',
        where: 'Forest chowki, Pimpri',
        note: 'Group size may be limited in the rains.',
      ),
    ],
    flora: ['Jamun', 'Hirda', 'Karvi'],
    fauna: ['Indian giant squirrel', 'Malabar whistling thrush'],
    gettingThere: 'About 80 km from Pune by way of Tamhini Ghat.',
    signal: 'None in the forest.',
    water: 'Streams until December. Carry two litres after that.',
    nightTempC: 15,
    amsRisk: AmsRisk.none,
    beginnerFriendly: true,
    safetyNote: 'Streams rise within minutes of heavy rain. Do not cross then.',
    access: Access.permitOnly,
    priceFromInr: 1300,
    scene: SceneSpec(
      seed: 97,
      land: Landform.jungle,
      ground: Ground.forestFloor,
      flora: Flora.broadleaf,
      air: Air.mist,
      rock: Rock.basalt,
      landmarks: {Landmark.river},
      hour: 8.5,
      relief: .5,
    ),
    status: TrekStatus.inReview,
    organiserId: Cast.rohan,
  ),
];
