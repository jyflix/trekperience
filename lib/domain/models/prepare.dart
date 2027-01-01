import '../../core/scenery/scene_spec.dart';
import '../json.dart';
import 'trek.dart';

enum GearCategory {
  wear('Clothes'),
  sleep('Sleep'),
  feet('Feet'),
  eat('Food and water'),
  safety('Safety'),
  docs('Papers'),
  hygiene('Hygiene'),
  tech('Gadgets');

  const GearCategory(this.label);

  final String label;
}

/// What about a trek makes an item worth its weight.
enum GearWhen { always, snow, monsoon, high, multiDay, coastal }

class GearItem {
  const GearItem({
    required this.id,
    required this.name,
    required this.category,
    required this.grams,
    this.when = const {GearWhen.always},
    required this.why,
    this.rentPerDayInr,
    this.essential = false,
    this.worn = false,
  });

  final String id;
  final String name;
  final GearCategory category;
  final int grams;

  /// Packed when any of these apply.
  final Set<GearWhen> when;
  final String why;

  /// Null when it is not for rent.
  final int? rentPerDayInr;

  /// Do not leave without it.
  final bool essential;

  /// On your body while you walk, so its weight is not in the rucksack.
  final bool worn;
}

abstract final class PackingList {
  /// The items from [catalog] that [trek] calls for in [month], in catalogue
  /// order.
  static List<GearItem> forTrek(Trek trek, int month, List<GearItem> catalog) {
    final conditions = conditionsFor(trek, month);
    return [
      for (final item in catalog)
        if (item.when.any(conditions.contains)) item,
    ];
  }

  static Set<GearWhen> conditionsFor(Trek trek, int month) => {
    GearWhen.always,
    if (_expectsSnow(trek, month)) GearWhen.snow,
    if (_inTheRains(trek.region, month)) GearWhen.monsoon,
    if (trek.high.altitudeM >= 3500) GearWhen.high,
    if (trek.days >= 2) GearWhen.multiDay,
    if (_onTheCoast(trek)) GearWhen.coastal,
  };

  /// Height above which a Himalayan trail usually has snow on it, by month.
  static const _snowlineM = [
    2600, 2600, 2900, 3400, 3900, 4400, //
    4900, 5000, 4900, 4400, 3700, 3000,
  ];

  static bool _expectsSnow(Trek trek, int month) =>
      trek.region.isHimalayan && trek.high.altitudeM >= _snowlineM[month - 1];

  /// Ladakh lies in the rain shadow; everywhere else June to September is wet.
  static bool _inTheRains(TrekRegion region, int month) =>
      region != TrekRegion.ladakh && month >= 6 && month <= 9;

  static bool _onTheCoast(Trek trek) =>
      trek.region == TrekRegion.islands ||
      trek.scene.land == Landform.coast ||
      trek.waypoints.any((waypoint) => waypoint.kind == WaypointKind.beach);
}

/// Something someone added to their own list.
class CustomItem {
  const CustomItem({required this.id, required this.name});

  final String id;
  final String name;

  Json toJson() => {'id': id, 'name': name};

  factory CustomItem.fromJson(Json j) => CustomItem(id: j.text('id'), name: j.text('name'));
}

/// One person's progress packing for one trek.
class Packing {
  const Packing({this.packed = const {}, this.custom = const []});

  /// Ids of packed items, from the gear catalogue and from [custom].
  final Set<String> packed;
  final List<CustomItem> custom;

  Packing copyWith({Set<String>? packed, List<CustomItem>? custom}) =>
      Packing(packed: packed ?? this.packed, custom: custom ?? this.custom);

  Json toJson() => {
    'packed': [...packed],
    'custom': [for (final item in custom) item.toJson()],
  };

  factory Packing.fromJson(Json j) =>
      Packing(packed: j.texts('packed').toSet(), custom: j.objects('custom', CustomItem.fromJson));
}

enum TrainingKind {
  cardio('Cardio'),
  strength('Strength'),
  hike('Hike'),
  mobility('Mobility'),
  rest('Rest');

  const TrainingKind(this.label);

  final String label;
}

class TrainingSession {
  const TrainingSession({
    required this.id,
    required this.title,
    required this.detail,
    required this.minutes,
    required this.kind,
  });

  final String id;
  final String title;
  final String detail;
  final int minutes;
  final TrainingKind kind;
}

class TrainingWeek {
  const TrainingWeek({required this.week, required this.focus, required this.sessions});

  final int week;
  final String focus;
  final List<TrainingSession> sessions;
}

class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.answer,
    required this.why,
  });

  final String question;
  final List<String> options;

  /// Index of the right one in [options].
  final int answer;
  final String why;
}

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.minutes,
    required this.cards,
    required this.quiz,
  });

  final String id;
  final String title;
  final int minutes;
  final List<String> cards;
  final List<QuizQuestion> quiz;
}
