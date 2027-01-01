import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../catalog/lessons_data.dart';
import '../gear_for.dart';
import 'bookings.dart';
import 'clock.dart';
import 'persisted_notifier.dart';
import 'personal_notifier.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// The trip that the lists of a trek are for: the signed-in person's next one
/// there, or the one they are on. Null while they have no date.
final preparedTripProvider = Provider.family<Trip?, String>((ref, trekId) {
  final today = ref.watch(todayProvider);
  for (final trip in ref.watch(myTripsProvider)) {
    if (trip.trek.id == trekId && trip.bookerGoes && trip.isAhead(today)) return trip;
  }
  return null;
});

/// What to bring on a trek, for the month the signed-in person is going in, or
/// this month when they have no date yet. A sleeping bag they rented is on it if
/// it is warm enough, even where a lighter one would do.
final packingListProvider = Provider.family<List<GearItem>, String>((ref, trekId) {
  final trek = ref.watch(trekByIdProvider(trekId));
  if (trek == null) return const [];
  final trip = ref.watch(preparedTripProvider(trekId));
  return gearFor(
    trek,
    trip?.batch.start.month ?? ref.watch(todayProvider).month,
    days: trip?.batch.days,
    rented: trip?.booking.extras.gearIds ?? const {},
  );
});

/// What the ticks for a trek are for at the moment, and before that for what,
/// newest first and a space apart.
///
/// A booking stands for itself. What is ticked while there is no date belongs
/// to the time after the last trip, `bk-1.after`, or after none, which is ''.
final _tickedForProvider = Provider.family<String, String>((ref, trekId) {
  final goes = [
    for (final trip in ref.watch(myTripsProvider))
      if (trip.trek.id == trekId && trip.bookerGoes) trip.booking,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final next = ref.watch(preparedTripProvider(trekId))?.booking.id;
  final all = [
    '',
    for (final booking in goes) ...[booking.id, '${booking.id}.after'],
  ];
  return all.take(next == null ? all.length : all.indexOf(next) + 1).toList().reversed.join(' ');
});

/// Ticks for one trip to a trek.
///
/// Who goes there again packs again, and needs another permit. So each booking
/// has ticks of its own. What was ticked before there was a date goes along
/// with the booking that is made next, and with no other.
mixin _PerTrip<T> on PersonalNotifier<T> {
  String get trekId;

  /// `packing` or `permits`.
  String get list;

  late List<String> _for;

  @override
  String get topic {
    _for = ref.watch(_tickedForProvider(trekId)).split(' ');
    return _topicOf(_for.first);
  }

  String _topicOf(String what) => what.isEmpty ? '$list.$trekId' : '$list.$trekId.$what';

  /// What was saved for something earlier, or null.
  T? _savedFor(String what) {
    try {
      final saved = ref.read(storeWriterProvider).read('${_topicOf(what)}.$owner');
      return saved == null ? null : decode(saved);
    } catch (_) {
      return null;
    }
  }

  bool get _hasDate => _for.first.isNotEmpty && !_for.first.endsWith('.after');

  /// What was ticked between the last booking and this one.
  T? _fromBefore() => _hasDate ? _savedFor(_for[1]) : null;
}

/// The signed-in person's progress packing for a trek, for the trip they have
/// booked there.
final packingProvider = NotifierProvider.family<PackingNotifier, Packing, String>(
  PackingNotifier.new,
);

/// Ticking off your own socks needs nobody's permission, so unlike the rest of
/// the store this asks for none. It works before signing in too.
class PackingNotifier extends PersonalNotifier<Packing> with _PerTrip<Packing> {
  PackingNotifier(this.trekId);

  @override
  final String trekId;

  @override
  String get list => 'packing';

  /// The demo has a list for a first trip, and people's own things stay on
  /// every list after the one they were put on.
  @override
  Packing seed() {
    final demo = peek(seedWorldProvider).packing[(owner, trekId)] ?? const Packing();
    if (_for.first.isEmpty) return demo;
    if (_fromBefore() ?? (_hasDate && _for[1].isEmpty ? demo : null) case final before?) {
      return before;
    }
    final last = _for.skip(1).map(_savedFor).nonNulls.firstOrNull ?? demo;
    return Packing(custom: last.custom);
  }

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

/// How many of the things nobody should go without are packed for a trek.
final essentialsProvider = Provider.family<({int done, int all}), String>((ref, trekId) {
  final musts = mustBring(ref.watch(packingListProvider(trekId)));
  final packed = ref.watch(packingProvider(trekId)).packed;
  return (done: packed.intersection(musts).length, all: musts.length);
});

/// The permits that everybody on a trek needs, by name.
final papersProvider = Provider.family<List<String>, String>(
  (ref, trekId) => [
    for (final permit in ref.watch(trekByIdProvider(trekId))?.permits ?? const <Permit>[])
      if (!permit.isForSome) permit.name,
  ],
);

/// The permits for a trek that the signed-in person has sorted out, by name.
final permitsDoneProvider = NotifierProvider.family<PermitsDoneNotifier, Set<String>, String>(
  PermitsDoneNotifier.new,
);

class PermitsDoneNotifier extends PersonalIds with _PerTrip<Set<String>> {
  PermitsDoneNotifier(this.trekId);

  @override
  final String trekId;

  @override
  String get list => 'permits';

  /// A permit is good for the days it was made out for. When the organiser
  /// moves the trip, they are all to be sorted out once more.
  String? _newStart;

  @override
  String get topic {
    final trip = ref.watch(preparedTripProvider(trekId));
    _newStart = trip == null || trip.booking.moved == null ? null : writeDate(trip.batch.start);
    return _newStart == null ? super.topic : '${super.topic}.$_newStart';
  }

  @override
  Set<String> seed() => _newStart == null ? _fromBefore() ?? const {} : const {};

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
