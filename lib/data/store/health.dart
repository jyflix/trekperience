import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'batches.dart';
import 'guard.dart';
import 'persisted_notifier.dart';
import 'roster.dart';
import 'world.dart';

/// Every health check, newest first. Screens want [batchHealthProvider].
final healthProvider = NotifierProvider<HealthNotifier, List<HealthReading>>(HealthNotifier.new);

/// The checks on one batch, newest first, each [HealthReading.among] the others.
/// Empty for people who may not see its roster.
final batchHealthProvider = Provider.family<List<HealthReading>, String>((ref, batchId) {
  if (!ref.watch(canViewRosterProvider(batchId))) return const [];
  final readings = [
    for (final reading in ref.watch(healthProvider))
      if (reading.batchId == batchId) reading,
  ];
  return [for (final reading in readings) reading.among(readings)];
});

class HealthNotifier extends PersistedList<HealthReading> with SeededState {
  @override
  String storeKey() => 'health';

  @override
  List<HealthReading> pick(SeedWorld world) => world.health;

  @override
  HealthReading readItem(Json json) => HealthReading.fromJson(json);

  @override
  Json writeItem(HealthReading item) => item.toJson();

  /// Notes one person's numbers. Only the batch's own leader can.
  HealthReading add({
    required String batchId,
    required String participantId,
    required int spo2,
    required int pulse,
    LakeLouise? score,
    required int altitudeM,
    String note = '',
  }) {
    guard.require(Permission.logHealth);
    final me = this.me;
    if (peek(batchByIdProvider(batchId))?.leaderId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'Someone else is leading that batch.');
    }
    final person = peek(rosterProvider(batchId))
        .where((entry) => entry.participant.id == participantId);
    if (person.isEmpty) {
      throw const StoreRefusal(Refusal.notFound, 'That person is not on this roster.');
    }
    // Wider than anyone alive, so that only slips of the finger are caught.
    if (spo2 < 40 || spo2 > 100 || pulse < 25 || pulse > 230) {
      throw const StoreRefusal(
        Refusal.invalid,
        'Check those numbers. Oxygen runs from 40 to 100, pulse from 25 to '
        '230.',
      );
    }
    final reading = HealthReading(
      id: ids.next('hr'),
      batchId: batchId,
      participantId: participantId,
      participantName: person.first.participant.name,
      spo2: spo2,
      pulse: pulse,
      score: score,
      altitudeM: altitudeM,
      at: now,
      byId: me.id,
      note: note.trim(),
    );
    state = [reading, ...state];
    return reading.among(state.where((other) => other.batchId == batchId));
  }
}
