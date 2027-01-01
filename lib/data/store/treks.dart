import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../catalog/treks_data.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'guard.dart';
import 'persisted_notifier.dart';
import 'personal_notifier.dart';
import 'reviews.dart';
import 'world.dart';

/// Every trek, including ones that are paused or waiting for approval. Screens
/// for trekkers want [liveTreksProvider].
final treksProvider = NotifierProvider<TreksNotifier, List<Trek>>(TreksNotifier.new);

final liveTreksProvider = Provider<List<Trek>>(
  (ref) => [
    for (final trek in ref.watch(treksProvider))
      if (trek.status == TrekStatus.live) trek,
  ],
);

final trekByIdProvider = Provider.family<Trek?, String>((ref, id) {
  for (final trek in ref.watch(treksProvider)) {
    if (trek.id == id) return trek;
  }
  return null;
});

class TreksNotifier extends PersistedNotifier<List<Trek>> with SeededState {
  static final _shipped = {for (final trek in catalogTreks) trek.id: trek};

  @override
  String storeKey() => 'treks';

  @override
  List<Trek> pick(SeedWorld world) => _rated([...catalogTreks, ...world.treks]);

  /// Shipped treks are not copied into storage. They carry closures and safety
  /// notes that an app update may correct, and a saved copy would go on showing
  /// the old ones.
  @override
  Object encode(List<Trek> value) => {
    'added': [
      for (final trek in value)
        if (!_shipped.containsKey(trek.id)) trek.toJson(),
    ],
    'status': {
      for (final trek in value)
        if (_shipped[trek.id] case final original? when original.status != trek.status)
          trek.id: trek.status.name,
    },
  };

  @override
  List<Trek> decode(Object json) {
    final saved = json as Json;
    final status = saved.object('status') ?? const {};
    return _rated([
      for (final trek in catalogTreks)
        trek.copyWith(status: enumOrNull(TrekStatus.values, status[trek.id])),
      ...saved.objects('added', Trek.fromJson),
    ]);
  }

  /// Takes a live trek off the list or puts it back. The organiser who listed
  /// it may, and so may an admin. Approval is a separate matter: this cannot
  /// publish a trek that has not been through it.
  void setPaused(String trekId, bool paused) {
    final trek = peek(trekByIdProvider(trekId));
    if (trek == null) {
      throw const StoreRefusal(Refusal.notFound, 'That trek is gone.');
    }
    if (!guard.can(Permission.decideApprovals)) {
      guard.require(Permission.submitTreks);
      if (trek.organiserId != me.id) {
        throw const StoreRefusal(
          Refusal.notYours,
          'Only an admin can pause a trek you did not list.',
        );
      }
    }
    final (from, to) = paused
        ? (TrekStatus.live, TrekStatus.paused)
        : (TrekStatus.paused, TrekStatus.live);
    if (trek.status != from) return;
    put(trek.copyWith(status: to));
    peek(auditProvider.notifier).record('${paused ? 'Paused' : 'Resumed'} ${trek.name}');
  }

  // For the store's own use, unchecked.

  /// Adds [trek], or replaces the one with its id.
  void put(Trek trek) {
    final known = state.any((other) => other.id == trek.id);
    state = [for (final other in state) other.id == trek.id ? trek : other, if (!known) trek];
  }

  /// Ratings are always the average of the reviews, so they are worked out
  /// again rather than saved.
  void refreshRatings() => state = _rated(state);

  List<Trek> _rated(List<Trek> treks) {
    final stars = <String, List<int>>{};
    for (final review in peek(reviewsProvider)) {
      stars.putIfAbsent(review.trekId, () => []).add(review.rating);
    }
    return [
      for (final trek in treks)
        switch (stars[trek.id]) {
          null => trek,
          final given => trek.copyWith(
            rating: (given.reduce((a, b) => a + b) / given.length * 10).roundToDouble() / 10,
            ratingCount: given.length,
          ),
        },
    ];
  }
}

/// Ids the signed-in person has kept for later.
final savedTreksProvider = NotifierProvider<SavedTreksNotifier, Set<String>>(
  SavedTreksNotifier.new,
);

class SavedTreksNotifier extends PersonalIds {
  @override
  String get topic => 'saved';

  @override
  Set<String> seed() => peek(seedWorldProvider).saved[owner] ?? const {};

  void toggle(String trekId) {
    guard.require(Permission.saveTreks);
    flip(trekId);
  }

  /// Keeps all of [trekIds], besides those that are kept already.
  void addAll(Iterable<String> trekIds) {
    guard.require(Permission.saveTreks);
    state = {...state, ...trekIds};
  }
}
