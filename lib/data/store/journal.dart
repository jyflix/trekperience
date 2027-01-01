import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// Everyone's logs, newest trek first. Screens want [myLogsProvider].
final journalProvider = NotifierProvider<JournalNotifier, List<TrekLog>>(JournalNotifier.new);

/// The signed-in person's logs, newest trek first.
final myLogsProvider = Provider<List<TrekLog>>((ref) {
  final me = ref.watch(currentUserProvider);
  return [
    for (final log in ref.watch(journalProvider))
      if (log.userId == me?.id) log,
  ];
});

/// Stamps, milestones and totals of the signed-in person. An empty passport,
/// with every milestone still to earn, when signed out.
final passportProvider = Provider<Passport>(
  (ref) => Passport.of(
    ref.watch(currentUserProvider)?.id ?? '',
    ref.watch(myLogsProvider),
    ref.watch(treksProvider),
  ),
);

class JournalNotifier extends PersistedList<TrekLog> with SeededState {
  @override
  String storeKey() => 'journal';

  @override
  List<TrekLog> pick(SeedWorld world) => world.logs;

  @override
  TrekLog readItem(Json json) => TrekLog.fromJson(json);

  @override
  Json writeItem(TrekLog item) => item.toJson();

  /// Writes down a trek from memory. Whatever is left out comes from the trek
  /// itself.
  ///
  /// It fills the passport but earns no XP: that is for treks the app was there
  /// for, recorded live or walked with a batch.
  TrekLog add({
    required String trekId,
    required DateTime startedAt,
    Duration? duration,
    double? distanceKm,
    int? ascentM,
    int? maxAltitudeM,
    String notes = '',
    List<String> photos = const [],
    Set<String> spotted = const {},
    bool finished = true,
  }) {
    guard.require(Permission.trackTreks);
    final trek = peek(trekByIdProvider(trekId));
    if (trek == null) {
      throw const StoreRefusal(Refusal.notFound, 'That trek is gone.');
    }
    if (startedAt.isAfter(now)) {
      throw const StoreRefusal(
        Refusal.invalid,
        'The journal is for treks you have already walked.',
      );
    }
    final whole = _wholeTrek(trek, me.id, startedAt);
    final log = whole.copyWith(
      duration: duration,
      distanceKm: distanceKm,
      ascentM: ascentM,
      maxAltitudeM: maxAltitudeM,
      notes: notes.trim(),
      photos: photos,
      spotted: spotted,
      finished: finished,
    );
    _insert(log);
    return log;
  }

  /// Changes one of your own logs: notes, photos, what you spotted.
  void update(String id, TrekLog Function(TrekLog log) edit) {
    final log = _mine(id);
    state = _sorted([for (final other in state) other.id == id ? edit(log) : other]);
  }

  /// The XP stays: it was for the walk, not for the note about it.
  void remove(String id) {
    _mine(id);
    state = [
      for (final log in state)
        if (log.id != id) log,
    ];
  }

  /// Puts back one of your own logs that [remove] has just taken out, exactly as
  /// it was. It earned its XP before, and never lost it.
  void restore(TrekLog log) {
    if (guard.requireActive().id != log.userId) {
      throw const StoreRefusal(Refusal.notYours, 'That entry is from somebody else’s journal.');
    }
    if (state.any((other) => other.id == log.id)) return;
    _insert(log);
  }

  // For the store's own use, unchecked.

  /// Saves a walk the app recorded, with the XP it adds to its expedition.
  void record(TrekLog log) {
    final xp = _xpOfAdding(log);
    _insert(log);
    peek(usersProvider.notifier).award(log.userId, xp);
  }

  /// Gives someone who walked with a batch the whole trek, unless their own
  /// recordings hold all of it. An hour recorded on the first day, or a day on
  /// which they turned back, must not cost them the rest. But whoever wrote down
  /// that they turned back on this trek knows best.
  void stampFor(String userId, Batch batch) {
    final trek = peek(trekByIdProvider(batch.trekId));
    if (trek == null) return;
    final during = [
      for (final log in state)
        if (!log.simulated &&
            log.userId == userId &&
            log.trekId == batch.trekId &&
            batch.dayNumberOn(log.startedAt) != null)
          log,
    ];
    final recorded = during.where((log) => log.viaLive);
    final told = during.where((log) => !log.viaLive);
    final written = told.where((log) => log.finished).firstOrNull ?? told.firstOrNull;
    if (written?.batchId != null) return;
    if (recorded.isNotEmpty &&
        Expedition(trekId: trek.id, trek: trek, logs: [...recorded]).isRecordedWhole) {
      return;
    }
    // Somebody who was quicker to write it down has the log. It only lacks the
    // word that the app was there.
    final log =
        written?.copyWith(batchId: batch.id) ??
        _wholeTrek(
          trek,
          userId,
          batch.start.add(const Duration(hours: 7)),
        ).copyWith(batchId: batch.id);
    final xp = _xpOfAdding(log);
    if (written == null) {
      _insert(log);
    } else {
      state = [for (final other in state) other.id == log.id ? log : other];
    }
    peek(usersProvider.notifier).award(userId, xp);
    peek(noticesProvider.notifier).send(
      to: userId,
      kind: NoticeKind.community,
      title: log.finished ? '${trek.name} is in your passport' : 'Your days on ${trek.name} count',
      body: written == null
          ? 'It earned you $xp XP. Add your notes and photos.'
          : log.finished
          ? 'You wrote it down yourself. Walking it with the batch earned you $xp XP.'
          : 'You wrote down that you turned back. What you walked with the batch earned you $xp XP.',
      route: Routes.journalEntry(log.id),
    );
  }

  /// What [log] adds to the XP of the expedition it belongs to, so that a trek
  /// earns the same in one log or in five. What they wrote down from memory
  /// earned nothing, and takes nothing away either.
  int _xpOfAdding(TrekLog log) {
    final trek = peek(trekByIdProvider(log.trekId));
    final earned = [
      for (final other in state)
        if (other.userId == log.userId &&
            other.trekId == log.trekId &&
            other.id != log.id &&
            (other.viaLive || other.batchId != null))
          other,
    ];
    int worth(List<TrekLog> logs) => Expedition.of(
      logs,
      (_) => trek,
    ).fold(0, (sum, expedition) => sum + Xp.forExpedition(expedition));
    return math.max(0, worth([...earned, log]) - worth(earned));
  }

  TrekLog _wholeTrek(Trek trek, String userId, DateTime startedAt) => TrekLog(
    id: ids.next('lg'),
    userId: userId,
    trekId: trek.id,
    startedAt: startedAt,
    duration: trek.hoursOnFoot,
    distanceKm: trek.distanceKm,
    ascentM: trek.ascentM,
    maxAltitudeM: trek.high.altitudeM,
  );

  TrekLog _mine(String id) {
    final me = guard.requireActive();
    for (final log in state) {
      if (log.id == id && log.userId == me.id) return log;
    }
    throw const StoreRefusal(Refusal.notFound, 'That entry is not in your journal.');
  }

  void _insert(TrekLog log) => state = _sorted([log, ...state]);

  static List<TrekLog> _sorted(List<TrekLog> logs) =>
      logs..sort((a, b) => b.startedAt.compareTo(a.startedAt));
}
