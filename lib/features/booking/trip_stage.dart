import 'package:flutter/foundation.dart';

import '../../data/store/bookings.dart';
import '../../domain/domain.dart';

/// Where a trip stands on a given day: how long is left, or how far in it is.
@immutable
class TripStage {
  const TripStage._({
    required this.figure,
    required this.words,
    required this.behind,
    required this.ahead,
    this.from,
  });

  factory TripStage.of(Trip trip, DateTime today) {
    final batch = trip.batch;
    final days = trip.daysToGo(today);
    if (days > 0) {
      final waited = trip.booking.createdAt.daysUntil(today).clamp(0, 400);
      return TripStage._(
        figure: days,
        words: days == 1 ? 'day\nto go' : 'days\nto go',
        behind: waited,
        ahead: days,
        from: days + waited,
      );
    }
    final number = batch.dayNumberOn(today) ?? batch.days;
    return TripStage._(
      figure: number,
      words: 'of ${batch.days}\n${batch.days == 1 ? 'day' : 'days'}',
      behind: number - 1,
      ahead: batch.days - number,
    );
  }

  /// The number to show large, and what it counts.
  final int figure;
  final String words;

  /// Days that are over, and days still to come.
  final int behind;
  final int ahead;

  /// What the number was on the day of booking.
  final int? from;

  /// Whether they are walking, or start today.
  bool get isOn => from == null;

  /// How much of the way is behind them, 0 to 1. Never quite at either end, so
  /// that there is always a bit of path to see.
  double get share => (behind / (behind + ahead).clamp(1, 1 << 30)).clamp(.1, 1.0);

  @override
  bool operator ==(Object other) =>
      other is TripStage &&
      other.figure == figure &&
      other.behind == behind &&
      other.ahead == ahead &&
      other.from == from;

  @override
  int get hashCode => Object.hash(figure, behind, ahead, from);
}
