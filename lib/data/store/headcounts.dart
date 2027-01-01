import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'batches.dart';
import 'guard.dart';
import 'persisted_notifier.dart';
import 'roster.dart';
import 'world.dart';

/// Every headcount, newest first. Screens want [batchHeadcountsProvider].
final headcountsProvider = NotifierProvider<HeadcountsNotifier, List<Headcount>>(
  HeadcountsNotifier.new,
);

/// The headcounts of one batch, newest first. Empty for people who may not see
/// its roster.
final batchHeadcountsProvider = Provider.family<List<Headcount>, String>(
  (ref, batchId) => [
    if (ref.watch(canViewRosterProvider(batchId)))
      for (final count in ref.watch(headcountsProvider))
        if (count.batchId == batchId) count,
  ],
);

/// Who the last headcount missed, and nobody has counted since. Whoever is no
/// longer checked in is not waited for.
final missingProvider = Provider.family<List<RosterEntry>, String>((ref, batchId) {
  final last = ref.watch(batchHeadcountsProvider(batchId)).firstOrNull;
  if (last == null || last.everyoneHere) return const [];
  return [
    for (final entry in ref.watch(rosterProvider(batchId)))
      if (entry.checkedIn &&
          (last.missingIds.isEmpty
              ? last.missing.contains(entry.participant.name)
              : last.missingIds.contains(entry.participant.id)))
        entry,
  ];
});

class HeadcountsNotifier extends PersistedList<Headcount> with SeededState {
  @override
  String storeKey() => 'headcounts';

  @override
  List<Headcount> pick(SeedWorld world) => world.headcounts;

  @override
  Headcount readItem(Json json) => Headcount.fromJson(json);

  @override
  Json writeItem(Headcount item) => item.toJson();

  /// Notes who was [here], by participant id. Only the batch's own leader
  /// counts, and only people who have checked in can be missed.
  Headcount record({required String batchId, required Set<String> here}) {
    guard.require(Permission.checkInTrekkers);
    final me = this.me;
    if (peek(batchByIdProvider(batchId))?.leaderId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'Someone else is leading that batch.');
    }
    final group = [
      for (final entry in peek(rosterProvider(batchId)))
        if (entry.checkedIn) entry.participant,
    ];
    if (group.isEmpty) {
      throw const StoreRefusal(
        Refusal.invalid,
        'Nobody is checked in yet, so there is nobody to count.',
      );
    }
    final missing = [
      for (final person in group)
        if (!here.contains(person.id)) person,
    ];
    final count = Headcount(
      id: ids.next('hc'),
      batchId: batchId,
      at: now,
      byId: me.id,
      total: group.length,
      missing: [for (final person in missing) person.name],
      missingIds: [for (final person in missing) person.id],
    );
    state = [count, ...state];
    return count;
  }
}
