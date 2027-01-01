import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'persisted_notifier.dart';
import 'world.dart';

/// Who did what, newest first. Entries are only ever added.
final auditProvider = NotifierProvider<AuditNotifier, List<AuditEntry>>(AuditNotifier.new);

class AuditNotifier extends PersistedList<AuditEntry> with SeededState {
  static const _keep = 500;

  @override
  String storeKey() => 'audit';

  @override
  List<AuditEntry> pick(SeedWorld world) => world.audit;

  @override
  AuditEntry readItem(Json json) => AuditEntry.fromJson(json);

  @override
  Json writeItem(AuditEntry item) => item.toJson();

  /// For the store's own use: notes what the signed-in account just did.
  void record(String text) {
    final actor = me;
    state = [
      AuditEntry(
        id: ids.next('au'),
        at: now,
        actorId: actor.id,
        actorName: actor.name,
        actorRole: actor.role,
        text: text,
      ),
      ...state.take(_keep - 1),
    ];
  }
}
