import '../json.dart';
import '../models/trek.dart';

/// The pages of the studio, in the order they are offered. Any can be opened
/// at any time.
enum StudioStep {
  where('Where', 'Where is it?'),
  walk('Walk', 'The walk, day by day'),
  months('Months', 'When to go'),
  safety('Safety', 'What can go wrong'),
  words('Words', 'In your words'),
  scene('Scene', 'How it looks'),
  send('Send', 'Price, and off it goes');

  const StudioStep(this.label, this.title);

  final String label;
  final String title;
}

/// The highest point of a day, when it is higher than where the day ends.
class StudioTop {
  const StudioTop({this.name = '', this.altitudeM, this.kind = WaypointKind.summit});

  final String name;
  final int? altitudeM;
  final WaypointKind kind;

  StudioTop copyWith({String? name, int? Function()? altitudeM, WaypointKind? kind}) => StudioTop(
    name: name ?? this.name,
    altitudeM: altitudeM == null ? this.altitudeM : altitudeM(),
    kind: kind ?? this.kind,
  );

  Json toJson() => {'name': name, 'altitudeM': altitudeM, 'kind': kind.name};

  factory StudioTop.fromJson(Json j) => StudioTop(
    name: j.text('name'),
    altitudeM: j.wholeOrNull('altitudeM'),
    kind: enumNamed(WaypointKind.values, j['kind'], WaypointKind.summit),
  );
}

/// One day as an organiser would tell it: where you end up, how far, how long,
/// how high. Where it starts is where the day before ended.
class StudioDay {
  const StudioDay({
    required this.key,
    this.byRoad = false,
    this.place = '',
    this.km,
    this.hours,
    this.altitudeM,
    this.top,
    this.note = '',
  });

  /// Stays with the day while others come and go.
  final int key;

  /// The drive in. Nothing is walked, and it ends at the trailhead.
  final bool byRoad;
  final String place;
  final double? km;
  final double? hours;
  final int? altitudeM;
  final StudioTop? top;
  final String note;

  StudioDay copyWith({
    int? key,
    bool? byRoad,
    String? place,
    double? Function()? km,
    double? Function()? hours,
    int? Function()? altitudeM,
    StudioTop? Function()? top,
    String? note,
  }) => StudioDay(
    key: key ?? this.key,
    byRoad: byRoad ?? this.byRoad,
    place: place ?? this.place,
    km: km == null ? this.km : km(),
    hours: hours == null ? this.hours : hours(),
    altitudeM: altitudeM == null ? this.altitudeM : altitudeM(),
    top: top == null ? this.top : top(),
    note: note ?? this.note,
  );

  Json toJson() => {
    'key': key,
    'byRoad': byRoad,
    'place': place,
    'km': km,
    'hours': hours,
    'altitudeM': altitudeM,
    'top': top?.toJson(),
    'note': note,
  };

  factory StudioDay.fromJson(Json j) => StudioDay(
    key: j.whole('key', 1),
    byRoad: j.flag('byRoad'),
    place: j.text('place'),
    km: j.realOrNull('km'),
    hours: j.realOrNull('hours'),
    altitudeM: j.wholeOrNull('altitudeM'),
    top: switch (j.object('top')) {
      final top? => StudioTop.fromJson(top),
      null => null,
    },
    note: j.text('note'),
  );
}
