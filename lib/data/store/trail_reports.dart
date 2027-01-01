import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'guard.dart';
import 'persisted_notifier.dart';
import 'users.dart';
import 'world.dart';

/// Newest first.
final trailReportsProvider = NotifierProvider<TrailReportsNotifier, List<TrailReport>>(
  TrailReportsNotifier.new,
);

/// Reports on one trek, newest first.
final trailReportsForProvider = Provider.family<List<TrailReport>, String>(
  (ref, trekId) => [
    for (final report in ref.watch(trailReportsProvider))
      if (report.trekId == trekId) report,
  ],
);

class TrailReportsNotifier extends PersistedList<TrailReport> with SeededState {
  @override
  String storeKey() => 'trail-reports';

  @override
  List<TrailReport> pick(SeedWorld world) => world.trailReports;

  @override
  TrailReport readItem(Json json) => TrailReport.fromJson(json);

  @override
  Json writeItem(TrailReport item) => item.toJson();

  /// Says what the path is like today. A leader's word counts as verified.
  TrailReport add({
    required String trekId,
    required TrailCondition condition,
    required String text,
  }) {
    guard.require(Permission.reportTrail);
    final me = this.me;
    if (text.trim().isEmpty) {
      throw const StoreRefusal(Refusal.invalid, 'Add a line about what you saw and where.');
    }
    final report = TrailReport(
      id: ids.next('tr'),
      trekId: trekId,
      authorId: me.id,
      condition: condition,
      text: text.trim(),
      at: now,
      verified: me.role == Role.leader,
    );
    state = [report, ...state];
    peek(usersProvider.notifier).award(me.id, Xp.trailReport);
    return report;
  }

  /// "I saw the same." Verifies the report when it comes from a leader, unless
  /// it is a sample: there was nothing to see.
  void confirm(String id) {
    guard.require(Permission.reportTrail);
    final me = this.me;
    final found = state.where((report) => report.id == id);
    if (found.isEmpty) {
      throw const StoreRefusal(Refusal.notFound, 'That report is gone.');
    }
    if (found.first.authorId == me.id) {
      throw const StoreRefusal(Refusal.invalid, 'Someone else has to confirm your report.');
    }
    state = [
      for (final report in state)
        report.id == id
            ? report.copyWith(
                confirmedBy: {...report.confirmedBy, me.id},
                verified: report.verified || (me.role == Role.leader && !report.isSample),
              )
            : report,
    ];
  }
}
