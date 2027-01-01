import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/scenery/scene_spec.dart';
import '../../data/store/session.dart';
import '../../domain/domain.dart';
import 'studio_day.dart';
import 'studio_scene.dart';

export 'studio_day.dart';

typedef LatLng = ({double lat, double lng});

/// A trek while it is being written. Anything may still be missing, which is
/// why this is not a [Trek]; [toTrek] makes one once nothing is.
@immutable
class StudioDraft {
  const StudioDraft({
    this.trekId,
    this.name = '',
    this.devanagari = '',
    this.state = '',
    this.region,
    this.district = '',
    this.gettingThere = '',
    this.baseName = '',
    this.baseAltitudeM,
    this.baseAt,
    this.highAt,
    this.days = const [StudioDay(key: 1)],
    this.best = const {},
    this.avoid = const {},
    this.nightTempC = 5,
    this.difficulty = Difficulty.moderate,
    this.beginnerFriendly = false,
    this.access = Access.open,
    this.accessNote = '',
    this.permits = const [],
    this.safetyNote = '',
    this.signal = '',
    this.water = '',
    this.sources = '',
    this.checkedOn,
    this.tagline = '',
    this.story = '',
    this.highlights = const ['', '', ''],
    this.flora = '',
    this.fauna = '',
    this.ownScene,
    this.seed = 41,
    this.priceInr,
    this.note = '',
    this.step = StudioStep.where,
    this.seen = const {StudioStep.where},
  });

  /// A listing that was sent in before, opened up again.
  factory StudioDraft.of(Trek trek) => StudioDraft(
    trekId: trek.id,
    name: trek.name,
    devanagari: trek.devanagari,
    state: trek.state,
    region: trek.region,
    district: trek.district,
    gettingThere: trek.gettingThere,
    baseName: trek.base.name,
    baseAltitudeM: trek.base.altitudeM,
    baseAt: (lat: trek.base.lat, lng: trek.base.lng),
    highAt: trek.high.lat == trek.base.lat && trek.high.lng == trek.base.lng
        ? null
        : (lat: trek.high.lat, lng: trek.high.lng),
    days: _daysOf(trek),
    best: {...trek.bestMonths},
    avoid: {...trek.avoidMonths},
    nightTempC: trek.nightTempC,
    difficulty: trek.difficulty,
    beginnerFriendly: trek.beginnerFriendly,
    access: trek.access == Access.closed ? Access.restricted : trek.access,
    accessNote: trek.accessNote,
    permits: trek.permits,
    safetyNote: trek.safetyNote,
    signal: trek.signal,
    water: trek.water,
    sources: trek.sources.join('\n'),
    checkedOn: DateTime.tryParse(trek.checkedOn),
    tagline: trek.tagline,
    story: trek.story,
    highlights: [
      for (var i = 0; i < math.max(3, trek.highlights.length); i++)
        i < trek.highlights.length ? trek.highlights[i] : '',
    ],
    flora: trek.flora.join(', '),
    fauna: trek.fauna.join(', '),
    ownScene: trek.scene,
    seed: trek.scene.seed,
    priceInr: trek.priceFromInr,
    step: StudioStep.send,
    seen: {...StudioStep.values},
  );

  final String? trekId;
  final String name, devanagari, state, district, gettingThere, baseName;
  final TrekRegion? region;
  final int? baseAltitudeM;
  final LatLng? baseAt;

  /// Null when nobody has marked it. The trailhead stands in for it then.
  final LatLng? highAt;
  final List<StudioDay> days;
  final Set<int> best, avoid;
  final int nightTempC;
  final Difficulty difficulty;
  final bool beginnerFriendly;
  final Access access;
  final String accessNote, safetyNote, signal, water;
  final List<Permit> permits;

  /// Where the facts come from, one source to a line.
  final String sources;

  /// The day the organiser says they last checked the facts. Nobody else can
  /// say so for them, so it stays null until they do.
  final DateTime? checkedOn;
  final String tagline, story;
  final List<String> highlights;

  /// Names with commas between them, as people type them.
  final String flora, fauna;

  /// Null while the scene is still made from the facts.
  final SceneSpec? ownScene;
  final int seed;
  final int? priceInr;

  /// For the admin who reads it.
  final String note;
  final StudioStep step;

  /// Pages that have been looked at. Only those point out what is missing.
  final Set<StudioStep> seen;

  /// Whether there is anything that would be a pity to lose.
  bool get isBlank =>
      name.trim().isEmpty && state.isEmpty && baseName.trim().isEmpty && baseAltitudeM == null;

  /// What the world looks like: chosen by hand, or read out of the facts.
  SceneSpec get scene => ownScene ?? sceneFrom(this);

  int get nextKey => days.fold(0, (top, day) => math.max(top, day.key)) + 1;

  /// Where a day starts, as far as is known.
  ({String place, int? altitudeM}) startOf(int index) {
    for (var i = index - 1; i >= 0; i--) {
      if (days[i].byRoad) continue;
      return (place: days[i].place.trim(), altitudeM: days[i].altitudeM);
    }
    return (place: baseName.trim(), altitudeM: baseAltitudeM);
  }

  double get totalKm => days.fold(0, (sum, day) => sum + (day.byRoad ? 0 : day.km ?? 0));

  /// The points of the route that are known so far. Enough for a profile from
  /// the second one on.
  List<Waypoint> get route {
    if (baseAltitudeM == null) return const [];
    final points = [
      Waypoint(name: baseName.trim(), km: 0, altitudeM: baseAltitudeM!, kind: WaypointKind.village),
    ];
    var km = 0.0;
    final last = days.lastWhere((day) => !day.byRoad, orElse: () => days.last);
    for (final day in days) {
      final walked = day.km ?? 0;
      if (day.byRoad || walked <= 0) continue;
      if (day.top case StudioTop(:final name, :final altitudeM?, :final kind)) {
        points.add(
          Waypoint(
            name: name.trim(),
            km: _tenth(km + walked / 2),
            altitudeM: altitudeM,
            kind: kind,
          ),
        );
      }
      km = _tenth(km + walked);
      if (day.altitudeM case final altitudeM?) {
        points.add(
          Waypoint(
            name: day.place.trim(),
            km: km,
            altitudeM: altitudeM,
            kind: identical(day, last) ? WaypointKind.village : WaypointKind.camp,
          ),
        );
      }
    }
    return points;
  }

  /// The highest point, wherever on the walk it is.
  Waypoint? get highest {
    Waypoint? high;
    for (final point in route) {
      if (high == null || point.altitudeM > high.altitudeM) high = point;
    }
    return high;
  }

  /// Heights slept at, night by night. The last day goes home.
  List<int> get nights => [
    for (final (i, day) in days.indexed)
      if (i < days.length - 1) ?(day.byRoad ? baseAltitudeM : day.altitudeM),
  ];

  /// The trek as it stands. What is missing is left blank or taken from what
  /// is there, which is fine for a preview; see `gapsIn` before sending it.
  Trek toTrek() {
    final points = route, high = highest;
    final start = baseAt ?? (lat: 0.0, lng: 0.0);
    return Trek(
      id: trekId ?? '',
      name: name.trim(),
      devanagari: devanagari.trim(),
      region: region ?? TrekRegion.garhwal,
      state: state,
      district: district.trim(),
      base: GeoSpot(
        name: baseName.trim(),
        altitudeM: baseAltitudeM ?? 0,
        lat: start.lat,
        lng: start.lng,
      ),
      high: GeoSpot(
        name: high?.name ?? baseName.trim(),
        altitudeM: high?.altitudeM ?? baseAltitudeM ?? 0,
        lat: (highAt ?? start).lat,
        lng: (highAt ?? start).lng,
      ),
      days: days.length,
      distanceKm: _tenth(totalKm),
      difficulty: difficulty,
      bestMonths: [...best]..sort(),
      avoidMonths: [...avoid]..sort(),
      tagline: tagline.trim(),
      story: story.trim(),
      highlights: [
        for (final line in highlights)
          if (line.trim().isNotEmpty) line.trim(),
      ],
      itinerary: [for (var i = 0; i < days.length; i++) _dayOf(i)],
      waypoints: points,
      permits: permits,
      flora: _list(flora),
      fauna: _list(fauna),
      gettingThere: gettingThere.trim(),
      signal: signal.trim(),
      water: water.trim(),
      nightTempC: nightTempC,
      amsRisk: amsRiskOf(this),
      beginnerFriendly: beginnerFriendly,
      safetyNote: safetyNote.trim(),
      access: access,
      accessNote: accessNote.trim(),
      priceFromInr: priceInr ?? 0,
      scene: scene,
      status: TrekStatus.inReview,
      sources: _list(sources, '\n'),
      checkedOn: checkedOn?.toIso8601String().substring(0, 10) ?? '',
    );
  }

  TrekDay _dayOf(int index) {
    final day = days[index], from = startOf(index);
    final to = day.byRoad ? baseName.trim() : day.place.trim();
    final over = day.top?.name.trim() ?? '';
    return TrekDay(
      day: index + 1,
      title: day.byRoad
          ? 'Drive to $to'
          : over.isNotEmpty && over != to
          ? '${from.place} to $to over $over'
          : from.place == to
          ? 'Around $to'
          : '${from.place} to $to',
      km: day.byRoad ? 0 : day.km ?? 0,
      hours: day.hours ?? 0,
      fromM: (day.byRoad ? baseAltitudeM : from.altitudeM) ?? 0,
      toM: (day.byRoad ? baseAltitudeM : day.altitudeM) ?? 0,
      note: day.note.trim(),
    );
  }

  static List<String> _list(String typed, [String between = ',']) => [
    for (final part in typed.split(between))
      if (part.trim().isNotEmpty) part.trim(),
  ];

  static double _tenth(double km) => (km * 10).roundToDouble() / 10;

  static List<StudioDay> _daysOf(Trek trek) {
    final days = <StudioDay>[];
    var km = 0.0;
    for (final day in trek.itinerary) {
      final from = km;
      km += day.km;
      final inside = trek.waypoints.where((p) => p.km > from + .05 && p.km < km - .05);
      final end = trek.waypoints.where((p) => (p.km - km).abs() <= .05).firstOrNull;
      Waypoint? top;
      for (final point in inside) {
        if (point.altitudeM > math.max(day.fromM, day.toM) &&
            (top == null || point.altitudeM > top.altitudeM)) {
          top = point;
        }
      }
      days.add(
        StudioDay(
          key: day.day,
          byRoad: day.km == 0,
          place: day.km == 0 ? '' : end?.name ?? day.title.split(' to ').last,
          km: day.km == 0 ? null : day.km,
          hours: day.hours == 0 ? null : day.hours,
          altitudeM: day.km == 0 ? null : day.toM,
          top: top == null
              ? null
              : StudioTop(name: top.name, altitudeM: top.altitudeM, kind: top.kind),
          note: day.note,
        ),
      );
    }
    return days.isEmpty ? const [StudioDay(key: 1)] : days;
  }

  StudioDraft copyWith({
    String? name,
    String? devanagari,
    String? state,
    TrekRegion? Function()? region,
    String? district,
    String? gettingThere,
    String? baseName,
    int? Function()? baseAltitudeM,
    LatLng? Function()? baseAt,
    LatLng? Function()? highAt,
    List<StudioDay>? days,
    Set<int>? best,
    Set<int>? avoid,
    int? nightTempC,
    Difficulty? difficulty,
    bool? beginnerFriendly,
    Access? access,
    String? accessNote,
    List<Permit>? permits,
    String? safetyNote,
    String? signal,
    String? water,
    String? sources,
    DateTime? Function()? checkedOn,
    String? tagline,
    String? story,
    List<String>? highlights,
    String? flora,
    String? fauna,
    SceneSpec? Function()? ownScene,
    int? seed,
    int? Function()? priceInr,
    String? note,
    StudioStep? step,
    Set<StudioStep>? seen,
  }) => StudioDraft(
    trekId: trekId,
    name: name ?? this.name,
    devanagari: devanagari ?? this.devanagari,
    state: state ?? this.state,
    region: region == null ? this.region : region(),
    district: district ?? this.district,
    gettingThere: gettingThere ?? this.gettingThere,
    baseName: baseName ?? this.baseName,
    baseAltitudeM: baseAltitudeM == null ? this.baseAltitudeM : baseAltitudeM(),
    baseAt: baseAt == null ? this.baseAt : baseAt(),
    highAt: highAt == null ? this.highAt : highAt(),
    days: days ?? this.days,
    best: best ?? this.best,
    avoid: avoid ?? this.avoid,
    nightTempC: nightTempC ?? this.nightTempC,
    difficulty: difficulty ?? this.difficulty,
    beginnerFriendly: beginnerFriendly ?? this.beginnerFriendly,
    access: access ?? this.access,
    accessNote: accessNote ?? this.accessNote,
    permits: permits ?? this.permits,
    safetyNote: safetyNote ?? this.safetyNote,
    signal: signal ?? this.signal,
    water: water ?? this.water,
    sources: sources ?? this.sources,
    checkedOn: checkedOn == null ? this.checkedOn : checkedOn(),
    tagline: tagline ?? this.tagline,
    story: story ?? this.story,
    highlights: highlights ?? this.highlights,
    flora: flora ?? this.flora,
    fauna: fauna ?? this.fauna,
    ownScene: ownScene == null ? this.ownScene : ownScene(),
    seed: seed ?? this.seed,
    priceInr: priceInr == null ? this.priceInr : priceInr(),
    note: note ?? this.note,
    step: step ?? this.step,
    seen: seen ?? this.seen,
  );
}

/// Above this height the highest night decides how the altitude risk is marked.
const _lowFrom = 2500, _moderateFrom = 3000, _highFrom = 3700;

/// The risk of altitude sickness, by the same measure as the treks that ship
/// with the app: the highest night, not the highest step.
AmsRisk amsRiskOf(StudioDraft draft) {
  final sleeps = draft.nights.fold(0, math.max);
  final high = draft.highest?.altitudeM ?? 0;
  return switch (sleeps) {
    >= _highFrom => AmsRisk.high,
    >= _moderateFrom => AmsRisk.moderate,
    _ when high >= _lowFrom || sleeps >= _lowFrom => AmsRisk.low,
    _ => AmsRisk.none,
  };
}

/// Lives as long as the app is open, so that the studio can be left to look
/// something up.
final studioDraftProvider = NotifierProvider<StudioDraftNotifier, StudioDraft>(
  StudioDraftNotifier.new,
);

class StudioDraftNotifier extends Notifier<StudioDraft> {
  @override
  StudioDraft build() {
    // Nobody finds somebody else's half-written trek.
    ref.watch(sessionProvider.select((session) => session.userId));
    return const StudioDraft();
  }

  void change(StudioDraft Function(StudioDraft draft) next) => state = next(state);

  void go(StudioStep step) => state = state.copyWith(step: step, seen: {...state.seen, step});

  void day(int key, StudioDay Function(StudioDay day) next) => state = state.copyWith(
    days: [for (final day in state.days) day.key == key ? next(day) : day],
  );

  /// Opens a listing that was turned down, to put right what was wrong.
  void reopen(Trek trek) => state = StudioDraft.of(trek);

  void put(StudioDraft draft) => state = draft;

  void clear() => state = const StudioDraft();
}
