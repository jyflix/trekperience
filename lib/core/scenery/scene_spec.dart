/// A [SceneSpec] is everything needed to paint a place.
///
/// Trekperience ships no photographs. Every trek carries one of these small
/// recipes and the scenery engine turns it into a living, lit, parallax
/// diorama. Organisers compose their own in the Trek Studio, so the spec is
/// plain data and round-trips through JSON.
library;

/// The silhouette of the land.
enum Landform {
  /// Sharp, faceted Himalayan peaks.
  alpine,

  /// Rounded grassland hills: Western Ghats, Dzükou, bugyals.
  rolling,

  /// Flat-topped basalt steps of the Sahyadri.
  mesa,

  /// Folded, barren cold-desert walls: Zanskar, Markha, Spiti.
  canyon,

  /// Headlands falling into the sea.
  coast,

  /// Steep, wet, wooded gorges: Khasi hills, Andaman.
  jungle,
}

/// What the walker is standing on.
enum Ground { snow, meadow, forestFloor, scree, sand, ice }

/// Trees and plants near the trail.
enum Flora { none, conifer, rhododendron, broadleaf, bamboo, palm, blossom }

/// Weather in the air.
enum Air { clear, cloud, mist, snow, rain }

/// The colour family of bare rock.
enum Rock { granite, basalt, ochre, slate, laterite }

/// Things people built or stop for.
enum Landmark {
  lake,
  river,
  sea,
  waterfall,
  tents,
  prayerFlags,
  fort,
  monastery,
  temple,
  rootBridge,
  steps,
}

class SceneSpec {
  const SceneSpec({
    required this.seed,
    required this.land,
    required this.ground,
    this.flora = Flora.none,
    this.air = Air.clear,
    this.rock = Rock.granite,
    this.landmarks = const {},
    this.hour = 7,
    this.relief = .6,
    this.snowline = 0,
  });

  /// Shapes the ridges. Two scenes with the same seed share a skyline.
  final int seed;
  final Landform land;
  final Ground ground;
  final Flora flora;
  final Air air;
  final Rock rock;
  final Set<Landmark> landmarks;

  /// The hour of day (0-24) this place looks most like itself.
  final double hour;

  /// How tall the far ridges stand, 0-1.
  final double relief;

  /// Share of the far ridges under snow, 0 (none) to 1 (all).
  final double snowline;

  SceneSpec copyWith({
    int? seed,
    Landform? land,
    Ground? ground,
    Flora? flora,
    Air? air,
    Rock? rock,
    Set<Landmark>? landmarks,
    double? hour,
    double? relief,
    double? snowline,
  }) => SceneSpec(
    seed: seed ?? this.seed,
    land: land ?? this.land,
    ground: ground ?? this.ground,
    flora: flora ?? this.flora,
    air: air ?? this.air,
    rock: rock ?? this.rock,
    landmarks: landmarks ?? this.landmarks,
    hour: hour ?? this.hour,
    relief: relief ?? this.relief,
    snowline: snowline ?? this.snowline,
  );

  Map<String, Object?> toJson() => {
    'seed': seed,
    'land': land.name,
    'ground': ground.name,
    'flora': flora.name,
    'air': air.name,
    'rock': rock.name,
    'landmarks': [for (final l in landmarks) l.name],
    'hour': hour,
    'relief': relief,
    'snowline': snowline,
  };

  factory SceneSpec.fromJson(Map<String, Object?> j) => SceneSpec(
    seed: (j['seed'] as num?)?.toInt() ?? 1,
    land: _byName(Landform.values, j['land'], Landform.alpine),
    ground: _byName(Ground.values, j['ground'], Ground.meadow),
    flora: _byName(Flora.values, j['flora'], Flora.none),
    air: _byName(Air.values, j['air'], Air.clear),
    rock: _byName(Rock.values, j['rock'], Rock.granite),
    landmarks: {
      for (final l in (j['landmarks'] as List?) ?? const [])
        ...Landmark.values.where((v) => v.name == l),
    },
    hour: (j['hour'] as num?)?.toDouble() ?? 7,
    relief: (j['relief'] as num?)?.toDouble() ?? .6,
    snowline: (j['snowline'] as num?)?.toDouble() ?? 0,
  );

  static T _byName<T extends Enum>(List<T> values, Object? name, T fallback) =>
      values.firstWhere((v) => v.name == name, orElse: () => fallback);

  @override
  bool operator ==(Object other) =>
      other is SceneSpec &&
      other.seed == seed &&
      other.land == land &&
      other.ground == ground &&
      other.flora == flora &&
      other.air == air &&
      other.rock == rock &&
      other.hour == hour &&
      other.relief == relief &&
      other.snowline == snowline &&
      other.landmarks.length == landmarks.length &&
      other.landmarks.containsAll(landmarks);

  @override
  int get hashCode => Object.hash(
    seed,
    land,
    ground,
    flora,
    air,
    rock,
    hour,
    relief,
    snowline,
    Object.hashAllUnordered(landmarks),
  );
}
