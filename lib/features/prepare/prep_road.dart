import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/climb_plan.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/prepare.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'packing_plan.dart';
import 'permit_check.dart';

/// What belongs to the weeks before a trek, in the order it comes up.
enum PrepPart { train, permits, pack, travel }

/// The weeks before a trek as a road in four stretches.
abstract final class PrepRoad {
  /// Days to go at the start of each stretch, and at the end of the road. The
  /// plan for training takes eight weeks. The rest is when the home screen
  /// starts to ask for it.
  static const marks = [56, 21, 10, 1, 0];

  /// Where someone stands with [daysToGo]: 0 at the start of the first
  /// stretch, 4 at the trailhead.
  static double at(int daysToGo) {
    if (daysToGo >= marks.first) return 0;
    for (var i = 0; i < marks.length - 1; i++) {
      if (daysToGo > marks[i + 1]) {
        return i + (marks[i] - daysToGo) / (marks[i] - marks[i + 1]);
      }
    }
    return marks.length - 1;
  }
}

/// How far someone is with getting ready for one trek.
class PrepState {
  PrepState({
    required this.trek,
    required this.trip,
    required this.today,
    required this.climb,
    required this.permits,
    required this.pack,
  });

  final Trek trek;

  /// Null while there is no date.
  final Trip? trip;
  final DateTime today;
  final ClimbPlan climb;
  final PermitCheck permits;
  final PackPlan pack;

  int? get daysToGo => trip?.daysToGo(today);
  bool get isUnderWay => (daysToGo ?? 1) <= 0;

  /// Papers and packing wait while nobody may go.
  bool get isShut => trek.access == Access.closed;

  bool isDone(PrepPart part) => switch (part) {
    PrepPart.train => climb.isReady,
    PrepPart.permits => permits.allSorted,
    PrepPart.pack => pack.ready,
    PrepPart.travel => isUnderWay,
  };

  /// What to do next. What is urgent changes as the day comes closer; the home
  /// screen asks in the same order.
  late final PrepPart next = () {
    final order = switch (daysToGo) {
      null || > 21 => const [PrepPart.train, PrepPart.permits, PrepPart.pack],
      > 10 => const [PrepPart.permits, PrepPart.train, PrepPart.pack],
      _ => const [PrepPart.pack, PrepPart.permits, PrepPart.train],
    };
    return order.firstWhere((part) => !isDone(part), orElse: () => PrepPart.travel);
  }();

  /// Where they stand on the road, or its start without a date.
  double get at => switch (daysToGo) {
    final days? => PrepRoad.at(days),
    null => 0,
  };
}

/// A trek someone is preparing for without a date, or instead of their next
/// trip. Kept while the app is open.
final pickedTrekProvider = NotifierProvider<PickedTrek, String?>(PickedTrek.new);

class PickedTrek extends Notifier<String?> {
  @override
  String? build() {
    // Somebody else on this phone has plans of their own.
    ref.watch(currentUserProvider.select((me) => me?.id));
    return null;
  }

  void pick(String? trekId) => state = trekId;
}

/// The preparation on show: for the picked trek, else for the next trip. Null
/// when there is neither.
final prepStateProvider = Provider.autoDispose<PrepState?>((ref) {
  final today = ref.watch(todayProvider);
  final picked = ref.watch(pickedTrekProvider);
  final trip = picked == null
      ? ref.watch(nextTripProvider)
      : ref.watch(preparedTripProvider(picked));
  final trek = trip?.trek ?? (picked == null ? null : ref.watch(trekByIdProvider(picked)));
  if (trek == null) return null;
  return PrepState(
    trek: trek,
    trip: trip,
    today: today,
    // Once they have left, what counts is still what fitted before that.
    climb: ClimbPlan(
      ref.watch(trainingProvider),
      daysToGo: switch (trip?.daysToGo(today)) {
        final days? => math.max(1, days),
        null => null,
      },
    ),
    permits: PermitCheck(
      trek,
      ref.watch(permitsDoneProvider(trek.id)),
      month: trip?.batch.start.month ?? today.month,
    ),
    pack: ref.watch(packPlanProvider(trek.id)),
  );
});
