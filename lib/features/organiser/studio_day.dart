import 'package:flutter/foundation.dart';

import '../../domain/domain.dart';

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
@immutable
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
}

/// One day as an organiser would tell it: where you end up, how far, how long,
/// how high. Where it starts is where the day before ended.
@immutable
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
    bool? byRoad,
    String? place,
    double? Function()? km,
    double? Function()? hours,
    int? Function()? altitudeM,
    StudioTop? Function()? top,
    String? note,
  }) => StudioDay(
    key: key,
    byRoad: byRoad ?? this.byRoad,
    place: place ?? this.place,
    km: km == null ? this.km : km(),
    hours: hours == null ? this.hours : hours(),
    altitudeM: altitudeM == null ? this.altitudeM : altitudeM(),
    top: top == null ? this.top : top(),
    note: note ?? this.note,
  );
}
