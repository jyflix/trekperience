import '../../core/scenery/scene_spec.dart';
import '../json.dart';

enum TrekRegion {
  garhwal('Garhwal'),
  kumaon('Kumaon'),
  himachal('Himachal'),
  kashmir('Kashmir'),
  ladakh('Ladakh'),
  sikkimDarjeeling('Sikkim & Darjeeling'),
  northeast('North-East'),
  sahyadri('Sahyadri'),
  westernGhats('Western Ghats'),
  aravalli('Aravalli'),
  islands('Islands');

  const TrekRegion(this.label);

  final String label;

  bool get isHimalayan => switch (this) {
    garhwal || kumaon || himachal || kashmir || ladakh || sikkimDarjeeling => true,
    northeast || sahyadri || westernGhats || aravalli || islands => false,
  };
}

enum Difficulty {
  easy('Easy'),
  moderate('Moderate'),
  difficult('Difficult'),
  expert('Expert');

  const Difficulty(this.label);

  final String label;
}

/// How likely altitude sickness is on the standard itinerary.
enum AmsRisk {
  none('None'),
  low('Low'),
  moderate('Moderate'),
  high('High');

  const AmsRisk(this.label);

  final String label;
}

enum Access {
  open('Open'),
  seasonal('Seasonal'),
  permitOnly('Permit only'),
  restricted('Restricted'),

  /// Shut by the authorities until further notice. Nothing can be sold on it.
  closed('Closed for now');

  const Access(this.label);

  final String label;
}

enum WaypointKind {
  village,
  camp,
  lake,
  meadow,
  pass,
  summit,
  water,
  fort,
  bridge,
  viewpoint,
  beach,
  monastery,
}

enum TrekStatus {
  live('Live'),
  inReview('In review'),
  paused('Paused'),
  rejected('Not approved');

  const TrekStatus(this.label);

  final String label;
}

class GeoSpot {
  const GeoSpot({
    required this.name,
    required this.altitudeM,
    required this.lat,
    required this.lng,
  });

  final String name;
  final int altitudeM;
  final double lat;
  final double lng;

  Json toJson() => {'name': name, 'altitudeM': altitudeM, 'lat': lat, 'lng': lng};

  factory GeoSpot.fromJson(Json j) => GeoSpot(
    name: j.text('name'),
    altitudeM: j.whole('altitudeM'),
    lat: j.real('lat'),
    lng: j.real('lng'),
  );
}

class Waypoint {
  const Waypoint({
    required this.name,
    required this.km,
    required this.altitudeM,
    required this.kind,
  });

  final String name;

  /// Distance walked from the trailhead.
  final double km;
  final int altitudeM;
  final WaypointKind kind;

  Json toJson() => {'name': name, 'km': km, 'altitudeM': altitudeM, 'kind': kind.name};

  factory Waypoint.fromJson(Json j) => Waypoint(
    name: j.text('name'),
    km: j.real('km'),
    altitudeM: j.whole('altitudeM'),
    kind: enumNamed(WaypointKind.values, j['kind'], WaypointKind.viewpoint),
  );
}

class TrekDay {
  const TrekDay({
    required this.day,
    required this.title,
    required this.km,
    required this.hours,
    required this.fromM,
    required this.toM,
    this.note = '',
  });

  final int day;
  final String title;
  final double km;
  final double hours;
  final int fromM;
  final int toM;
  final String note;

  Json toJson() => {
    'day': day,
    'title': title,
    'km': km,
    'hours': hours,
    'fromM': fromM,
    'toM': toM,
    'note': note,
  };

  factory TrekDay.fromJson(Json j) => TrekDay(
    day: j.whole('day', 1),
    title: j.text('title'),
    km: j.real('km'),
    hours: j.real('hours'),
    fromM: j.whole('fromM'),
    toM: j.whole('toM'),
    note: j.text('note'),
  );
}

class Permit {
  const Permit({required this.name, required this.where, this.note = ''});

  final String name;
  final String where;
  final String note;

  static final _someOnly = RegExp(r'foreign|\bonly\b|^camping', caseSensitive: false);

  /// Asked of some people only: foreign nationals, those who camp. Nobody
  /// should count a paper they do not need.
  bool get isForSome => _someOnly.hasMatch(name) || note.startsWith('Foreign nationals only');

  Json toJson() => {'name': name, 'where': where, 'note': note};

  factory Permit.fromJson(Json j) =>
      Permit(name: j.text('name'), where: j.text('where'), note: j.text('note'));
}

class Trek {
  const Trek({
    required this.id,
    required this.name,
    required this.devanagari,
    required this.region,
    required this.state,
    required this.district,
    required this.base,
    required this.high,
    required this.days,
    required this.distanceKm,
    required this.difficulty,
    required this.bestMonths,
    this.avoidMonths = const [],
    required this.tagline,
    required this.story,
    this.highlights = const [],
    this.itinerary = const [],
    required this.waypoints,
    this.permits = const [],
    this.flora = const [],
    this.fauna = const [],
    this.gettingThere = '',
    this.signal = '',
    this.water = '',
    required this.nightTempC,
    required this.amsRisk,
    this.beginnerFriendly = false,
    this.safetyNote = '',
    this.turnBackBy,
    this.outBy,
    this.access = Access.open,
    this.accessNote = '',
    required this.priceFromInr,
    required this.scene,
    this.status = TrekStatus.live,
    this.organiserId,
    this.rating = 0,
    this.ratingCount = 0,
    this.sources = const [],
    this.checkedOn = '',
  });

  final String id;
  final String name;
  final String devanagari;
  final TrekRegion region;
  final String state;
  final String district;

  /// The trailhead.
  final GeoSpot base;

  /// The highest point reached.
  final GeoSpot high;
  final int days;
  final double distanceKm;
  final Difficulty difficulty;

  /// Months (1-12) worth going in.
  final List<int> bestMonths;

  /// Months (1-12) it is closed or unsafe.
  final List<int> avoidMonths;
  final String tagline;
  final String story;
  final List<String> highlights;
  final List<TrekDay> itinerary;

  /// The route in walking order. Some stop at the high point, others follow
  /// the whole walk, so measure a route with [routeKm], not [distanceKm].
  final List<Waypoint> waypoints;
  final List<Permit> permits;
  final List<String> flora;
  final List<String> fauna;
  final String gettingThere;
  final String signal;
  final String water;
  final int nightTempC;
  final AmsRisk amsRisk;
  final bool beginnerFriendly;
  final String safetyNote;

  /// On a day trek with an hour of its own for turning round, that hour,
  /// "13:00". It is the one in [safetyNote].
  final String? turnBackBy;

  /// When everybody has to be out, where a gate or a forest closes for the
  /// night: "17:00".
  final String? outBy;
  final Access access;
  final String accessNote;
  final int priceFromInr;
  final SceneSpec scene;
  final TrekStatus status;

  /// Who listed it. Null for treks that ship with the app.
  final String? organiserId;

  /// Average of the reviews, 0 when there are none.
  final double rating;
  final int ratingCount;

  /// Web addresses the facts came from.
  final List<String> sources;

  /// When someone last checked the facts, "2026-05-31". Empty when unknown.
  final String checkedOn;

  double get routeKm => waypoints.isEmpty ? 0 : waypoints.last.km;

  /// The town the first day's drive leaves from: "Rishikesh" for "Drive
  /// Rishikesh to Lohajung". Null when the first day is on foot, or when its
  /// title does not say.
  String? get driveFrom {
    final first = itinerary.firstOrNull;
    if (first == null || first.km > 0) return null;
    for (final way in [
      RegExp(r'^Drive (?!to )(.+?) to '),
      RegExp(r'^(.+?) to .+ by road$'),
      RegExp(r'^Arrive in (.+)$'),
    ]) {
      if (way.firstMatch(first.title)?.group(1) case final town?) return town;
    }
    return null;
  }

  /// Where the walk comes out, when that is not where it went in. Null for a
  /// walk that returns, also when its route stops at the high point.
  Waypoint? get wayOut {
    final end = waypoints.lastOrNull;
    if (end == null || end.km < distanceKm * .75 || end.name.endsWith('(return)')) return null;
    String short(String name) => name.split(RegExp(r'\s*[,(]')).first;
    final starts = {short(base.name), short(waypoints.first.name)};
    return starts.contains(short(end.name)) ? null : end;
  }

  /// Metres climbed along the route, ignoring every descent.
  int get ascentM {
    var total = 0;
    for (var i = 1; i < waypoints.length; i++) {
      final gain = waypoints[i].altitudeM - waypoints[i - 1].altitudeM;
      if (gain > 0) total += gain;
    }
    return total;
  }

  /// Only about the months. A trek can be in season and [isClosed] all the
  /// same.
  bool isInSeason(int month) => bestMonths.contains(month);

  bool get isClosed => access == Access.closed;

  /// The first place still ahead of someone who has walked [km].
  Waypoint? waypointAfter(double km) {
    for (final waypoint in waypoints) {
      if (waypoint.km > km) return waypoint;
    }
    return null;
  }

  /// Height of the trail at [km], as a smooth line through the waypoints.
  ///
  /// Uses monotone cubic interpolation (Fritsch-Butland). A plain spline bulges
  /// past its points, which would draw a summit higher than the mountain.
  double altitudeAt(double km) {
    if (waypoints.isEmpty) return base.altitudeM.toDouble();
    if (km <= waypoints.first.km) return waypoints.first.altitudeM.toDouble();
    if (km >= waypoints.last.km) return waypoints.last.altitudeM.toDouble();

    var i = 0;
    while (km > waypoints[i + 1].km) {
      i++;
    }
    final from = waypoints[i], to = waypoints[i + 1];
    final span = to.km - from.km;
    final t = (km - from.km) / span, t2 = t * t, t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * from.altitudeM +
        (t3 - 2 * t2 + t) * span * _slopeAt(i) +
        (3 * t2 - 2 * t3) * to.altitudeM +
        (t3 - t2) * span * _slopeAt(i + 1);
  }

  /// Steepness of the smooth line at waypoint [i], flat at every crest and dip.
  double _slopeAt(int i) {
    double gradient(int a, int b) {
      final run = waypoints[b].km - waypoints[a].km;
      if (run <= 0) return 0;
      return (waypoints[b].altitudeM - waypoints[a].altitudeM) / run;
    }

    if (i == 0) return gradient(0, 1);
    if (i == waypoints.length - 1) return gradient(i - 1, i);
    final before = gradient(i - 1, i), after = gradient(i, i + 1);
    if (before * after <= 0) return 0;
    final runBefore = waypoints[i].km - waypoints[i - 1].km;
    final runAfter = waypoints[i + 1].km - waypoints[i].km;
    final w1 = 2 * runAfter + runBefore, w2 = runAfter + 2 * runBefore;
    return (w1 + w2) / (w1 / before + w2 / after);
  }

  Trek copyWith({
    String? id,
    String? name,
    String? devanagari,
    TrekRegion? region,
    String? state,
    String? district,
    GeoSpot? base,
    GeoSpot? high,
    int? days,
    double? distanceKm,
    Difficulty? difficulty,
    List<int>? bestMonths,
    List<int>? avoidMonths,
    String? tagline,
    String? story,
    List<String>? highlights,
    List<TrekDay>? itinerary,
    List<Waypoint>? waypoints,
    List<Permit>? permits,
    List<String>? flora,
    List<String>? fauna,
    String? gettingThere,
    String? signal,
    String? water,
    int? nightTempC,
    AmsRisk? amsRisk,
    bool? beginnerFriendly,
    String? safetyNote,
    String? turnBackBy,
    String? outBy,
    Access? access,
    String? accessNote,
    int? priceFromInr,
    SceneSpec? scene,
    TrekStatus? status,
    String? organiserId,
    double? rating,
    int? ratingCount,
    List<String>? sources,
    String? checkedOn,
  }) => Trek(
    id: id ?? this.id,
    name: name ?? this.name,
    devanagari: devanagari ?? this.devanagari,
    region: region ?? this.region,
    state: state ?? this.state,
    district: district ?? this.district,
    base: base ?? this.base,
    high: high ?? this.high,
    days: days ?? this.days,
    distanceKm: distanceKm ?? this.distanceKm,
    difficulty: difficulty ?? this.difficulty,
    bestMonths: bestMonths ?? this.bestMonths,
    avoidMonths: avoidMonths ?? this.avoidMonths,
    tagline: tagline ?? this.tagline,
    story: story ?? this.story,
    highlights: highlights ?? this.highlights,
    itinerary: itinerary ?? this.itinerary,
    waypoints: waypoints ?? this.waypoints,
    permits: permits ?? this.permits,
    flora: flora ?? this.flora,
    fauna: fauna ?? this.fauna,
    gettingThere: gettingThere ?? this.gettingThere,
    signal: signal ?? this.signal,
    water: water ?? this.water,
    nightTempC: nightTempC ?? this.nightTempC,
    amsRisk: amsRisk ?? this.amsRisk,
    beginnerFriendly: beginnerFriendly ?? this.beginnerFriendly,
    safetyNote: safetyNote ?? this.safetyNote,
    turnBackBy: turnBackBy ?? this.turnBackBy,
    outBy: outBy ?? this.outBy,
    access: access ?? this.access,
    accessNote: accessNote ?? this.accessNote,
    priceFromInr: priceFromInr ?? this.priceFromInr,
    scene: scene ?? this.scene,
    status: status ?? this.status,
    organiserId: organiserId ?? this.organiserId,
    rating: rating ?? this.rating,
    ratingCount: ratingCount ?? this.ratingCount,
    sources: sources ?? this.sources,
    checkedOn: checkedOn ?? this.checkedOn,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'devanagari': devanagari,
    'region': region.name,
    'state': state,
    'district': district,
    'base': base.toJson(),
    'high': high.toJson(),
    'days': days,
    'distanceKm': distanceKm,
    'difficulty': difficulty.name,
    'bestMonths': bestMonths,
    'avoidMonths': avoidMonths,
    'tagline': tagline,
    'story': story,
    'highlights': highlights,
    'itinerary': [for (final day in itinerary) day.toJson()],
    'waypoints': [for (final waypoint in waypoints) waypoint.toJson()],
    'permits': [for (final permit in permits) permit.toJson()],
    'flora': flora,
    'fauna': fauna,
    'gettingThere': gettingThere,
    'signal': signal,
    'water': water,
    'nightTempC': nightTempC,
    'amsRisk': amsRisk.name,
    'beginnerFriendly': beginnerFriendly,
    'safetyNote': safetyNote,
    'turnBackBy': turnBackBy,
    'outBy': outBy,
    'access': access.name,
    'accessNote': accessNote,
    'priceFromInr': priceFromInr,
    'scene': scene.toJson(),
    'status': status.name,
    'organiserId': organiserId,
    'rating': rating,
    'ratingCount': ratingCount,
    'sources': sources,
    'checkedOn': checkedOn,
  };

  factory Trek.fromJson(Json j) => Trek(
    id: j.text('id'),
    name: j.text('name'),
    devanagari: j.text('devanagari'),
    region: enumNamed(TrekRegion.values, j['region'], TrekRegion.garhwal),
    state: j.text('state'),
    district: j.text('district'),
    base: GeoSpot.fromJson(j.object('base') ?? const {}),
    high: GeoSpot.fromJson(j.object('high') ?? const {}),
    days: j.whole('days', 1),
    distanceKm: j.real('distanceKm'),
    difficulty: enumNamed(Difficulty.values, j['difficulty'], Difficulty.moderate),
    bestMonths: j.wholes('bestMonths'),
    avoidMonths: j.wholes('avoidMonths'),
    tagline: j.text('tagline'),
    story: j.text('story'),
    highlights: j.texts('highlights'),
    itinerary: j.objects('itinerary', TrekDay.fromJson),
    waypoints: j.objects('waypoints', Waypoint.fromJson),
    permits: j.objects('permits', Permit.fromJson),
    flora: j.texts('flora'),
    fauna: j.texts('fauna'),
    gettingThere: j.text('gettingThere'),
    signal: j.text('signal'),
    water: j.text('water'),
    nightTempC: j.whole('nightTempC'),
    amsRisk: enumNamed(AmsRisk.values, j['amsRisk'], AmsRisk.moderate),
    beginnerFriendly: j.flag('beginnerFriendly'),
    safetyNote: j.text('safetyNote'),
    turnBackBy: j.textOrNull('turnBackBy'),
    outBy: j.textOrNull('outBy'),
    // Nor may one we cannot read open a closed trail.
    access: enumNamed(Access.values, j['access'], Access.closed),
    accessNote: j.text('accessNote'),
    priceFromInr: j.whole('priceFromInr'),
    scene: SceneSpec.fromJson(j.object('scene') ?? const {}),
    // A status we cannot read must not publish the trek by accident.
    status: enumNamed(TrekStatus.values, j['status'], TrekStatus.inReview),
    organiserId: j.textOrNull('organiserId'),
    rating: j.real('rating'),
    ratingCount: j.whole('ratingCount'),
    sources: j.texts('sources'),
    checkedOn: j.text('checkedOn'),
  );
}
