import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../catalog/gear_data.dart';
import '../catalog/lessons_data.dart';
import 'bookings.dart';
import 'clock.dart';
import 'personal_notifier.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// What to bring on a trek, for the month the signed-in person is going in, or
/// this month when they have no date yet.
final packingListProvider = Provider.family<List<GearItem>, String>((ref, trekId) {
  final trek = ref.watch(trekByIdProvider(trekId));
  if (trek == null) return const [];
  final today = ref.watch(todayProvider);
  final month = [
    for (final trip in ref.watch(myTripsProvider))
      if (trip.trek.id == trekId && trip.isAhead(today)) trip.batch.start.month,
    today.month,
  ].first;
  return PackingList.forTrek(trek, month, gearCatalog);
});

/// The signed-in person's progress packing for a trek.
final packingProvider = NotifierProvider.family<PackingNotifier, Packing, String>(
  PackingNotifier.new,
);

/// Ticking off your own socks needs nobody's permission, so unlike the rest of
/// the store this asks for none. It works before signing in too.
class PackingNotifier extends PersonalNotifier<Packing> {
  PackingNotifier(this.trekId);

  final String trekId;

  @override
  String get topic => 'packing.$trekId';

  @override
  Packing seed() => peek(seedWorldProvider).packing[(owner, trekId)] ?? const Packing();

  @override
  Packing decode(Object json) => Packing.fromJson(json as Json);

  @override
  Object encode(Packing value) => value.toJson();

  void toggle(String itemId) => state = state.copyWith(
    packed: state.packed.contains(itemId)
        ? state.packed.difference({itemId})
        : {...state.packed, itemId},
  );

  void addCustom(String name) {
    if (name.trim().isEmpty) return;
    state = state.copyWith(
      custom: [
        ...state.custom,
        CustomItem(id: ids.next('my'), name: name.trim()),
      ],
    );
  }

  void removeCustom(String id) => state = state.copyWith(
    packed: state.packed.difference({id}),
    custom: [
      for (final item in state.custom)
        if (item.id != id) item,
    ],
  );

  /// Unpacks everything. Items people added themselves stay on the list.
  void reset() => state = state.copyWith(packed: const {});
}

/// The permits for a trek that the signed-in person has sorted out, by name.
final permitsDoneProvider = NotifierProvider.family<PermitsDoneNotifier, Set<String>, String>(
  PermitsDoneNotifier.new,
);

class PermitsDoneNotifier extends PersonalIds {
  PermitsDoneNotifier(this.trekId);

  final String trekId;

  @override
  String get topic => 'permits.$trekId';

  @override
  Set<String> seed() => const {};

  void toggle(String permit) => flip(permit);
}

/// Ids of the training sessions the signed-in person has done.
final trainingProvider = NotifierProvider<TrainingNotifier, Set<String>>(TrainingNotifier.new);

class TrainingNotifier extends PersonalIds {
  @override
  String get topic => 'training';

  @override
  Set<String> seed() => peek(seedWorldProvider).training[owner] ?? const {};

  void toggle(String sessionId) {
    guard.require(Permission.takeLessons);
    flip(sessionId);
  }
}

/// Lesson id to the best number of right answers. A lesson that is not in here
/// has not been finished.
final learnProvider = NotifierProvider<LearnNotifier, Map<String, int>>(LearnNotifier.new);

class LearnNotifier extends PersonalNotifier<Map<String, int>> {
  @override
  String get topic => 'lessons';

  @override
  Map<String, int> seed() => peek(seedWorldProvider).lessons[owner] ?? const {};

  @override
  Map<String, int> decode(Object json) => {
    for (final MapEntry(:key, :value) in (json as Json).entries)
      if (value is int) key: value,
  };

  @override
  Object encode(Map<String, int> value) => value;

  /// Notes how many answers were right and returns the XP it earned. Taking a
  /// lesson again only pays for getting further than last time.
  int complete(String lessonId, int rightAnswers) {
    guard.require(Permission.takeLessons);
    final questions = [
      for (final lesson in lessons)
        if (lesson.id == lessonId) lesson.quiz.length,
    ].firstOrNull;
    if (questions == null) return 0;
    final right = rightAnswers.clamp(0, questions);
    final before = state[lessonId];
    state = {...state, lessonId: math.max(before ?? 0, right)};

    final xp =
        (before == null ? Xp.lesson : 0) + math.max(0, right - (before ?? 0)) * Xp.rightAnswer;
    // Nobody to give it to when signed out.
    if (peek(currentUserProvider) case final me? when xp > 0) {
      peek(usersProvider.notifier).award(me.id, xp);
      return xp;
    }
    return 0;
  }
}
