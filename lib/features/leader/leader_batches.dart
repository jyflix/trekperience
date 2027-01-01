import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/headcounts.dart';
import '../../data/store/health.dart';
import '../../data/store/incidents.dart';
import '../../data/store/room.dart';
import '../../data/store/roster.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'briefing_note.dart';
import 'health_rounds.dart';
import 'incident_words.dart';
import 'next_step.dart';
import 'trail_day.dart';

/// The batches a leader still has to do with: the one on the trail first, then
/// by date. One that was never closed stays until it is, also when nobody
/// marked it as started.
final ledBatchesProvider = Provider<List<Batch>>((ref) {
  final today = ref.watch(todayProvider);
  final mine = ref.watch(myBatchesProvider).where((batch) => !batch.isOver);
  return [
    ...mine.where((batch) => batch.status == BatchStatus.onTrail),
    ...mine.where(
      (batch) =>
          batch.status == BatchStatus.open &&
          (today.daysUntil(batch.end) >= 0 || ref.watch(wasWalkedProvider(batch.id))),
    ),
  ];
});

/// A call from any of them is theirs to answer, not only from the one their day
/// is about.
final ledIdsProvider = Provider<Set<String>>(
  (ref) => {for (final batch in ref.watch(ledBatchesProvider)) batch.id},
);

/// The batches they have led, latest first.
final pastBatchesProvider = Provider<List<Batch>>(
  (ref) => [
    for (final batch in ref.watch(myBatchesProvider).reversed)
      if (batch.status == BatchStatus.completed) batch,
  ],
);

/// The batches whose last day is over and that nobody has closed, oldest first.
final _leftOpenProvider = Provider<List<Batch>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (final batch in ref.watch(ledBatchesProvider))
      if (today.daysUntil(batch.end) < 0) batch,
  ];
});

/// The one they are out with or that starts today.
final _ofTodayProvider = Provider<Batch?>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(ledBatchesProvider)
      .where((batch) => today.daysUntil(batch.start) <= 0 && today.daysUntil(batch.end) >= 0)
      .firstOrNull;
});

/// The batch a leader's day is about. Somebody who is still missing comes first,
/// whenever that was. Then the one of today: people wait at its trailhead, while
/// an old one only wants closing.
final currentBatchProvider = Provider<Batch?>((ref) {
  final left = ref.watch(_leftOpenProvider);
  return left.where((batch) => ref.watch(missingProvider(batch.id)).isNotEmpty).firstOrNull ??
      ref.watch(_ofTodayProvider) ??
      left.firstOrNull;
});

/// The one after that.
final nextBatchProvider = Provider<Batch?>((ref) {
  final current = ref.watch(currentBatchProvider), left = ref.watch(_leftOpenProvider);
  return ref
      .watch(ledBatchesProvider)
      .where((batch) => batch.id != current?.id && !left.contains(batch))
      .firstOrNull;
});

/// What still wants closing beside the batch the day is about.
final toCloseProvider = Provider<List<Batch>>((ref) {
  final current = ref.watch(currentBatchProvider);
  return [
    for (final batch in ref.watch(_leftOpenProvider))
      if (batch.id != current?.id) batch,
  ];
});

/// The batch the Roster tab shows: the one they picked, else the one they are
/// out with, the next one, or the last.
final shownBatchProvider = Provider<Batch?>((ref) {
  final chosen = ref.watch(chosenBatchProvider);
  return (chosen == null
          ? null
          : ref.watch(myBatchesProvider).where((batch) => batch.id == chosen).firstOrNull) ??
      ref.watch(currentBatchProvider) ??
      ref.watch(nextBatchProvider) ??
      ref.watch(pastBatchesProvider).firstOrNull;
});

/// The batch that passes are read for: the one they picked on the Roster tab when
/// people can be checked in to it, else the one of today, also while somebody of
/// the batch before is still missing.
final scannedBatchProvider = Provider<Batch?>((ref) {
  final chosen = ref.watch(chosenBatchProvider), today = ref.watch(todayProvider);
  return ref
          .watch(ledBatchesProvider)
          .where((batch) => batch.id == chosen && today.daysUntil(batch.start) <= 0)
          .firstOrNull ??
      ref.watch(_ofTodayProvider) ??
      ref.watch(currentBatchProvider);
});

/// Which batch they picked on the Roster tab. Null follows the day. Other
/// screens set it before they open the tab.
final chosenBatchProvider = NotifierProvider<ChosenBatch, String?>(ChosenBatch.new);

class ChosenBatch extends Notifier<String?> {
  @override
  String? build() {
    // Somebody else's choice means nothing to the next person who signs in.
    ref.watch(currentUserProvider.select((user) => user?.id));
    return null;
  }

  void choose(String? batchId) => state = batchId;
}

/// The days of a batch, as far as its itinerary knows them.
TrailDay? dayOf(Trek? trek, Batch batch, DateTime date) {
  final number = batch.dayNumberOn(date);
  return trek == null || number == null ? null : TrailDay.of(trek, number);
}

/// What the room has been told about day [number], if anything.
Briefing? briefingFor(int number, DateTime date, List<RoomMessage> room) {
  for (final message in room.reversed) {
    final told = briefingIn(message, date: date);
    if (told != null && told.day == number) return told;
  }
  return null;
}

/// When [day] happens on [date]. Without a briefing the first day begins at
/// the time people report, and every other one at [usualStart].
DayTimes timesOf(
  TrailDay day,
  DateTime date,
  Batch batch, {
  List<RoomMessage> room = const [],
  List<HealthReading> readings = const [],
}) {
  final told = briefingFor(day.number, date, room);
  return DayTimes(
    day,
    start: told?.start ?? (day.number == 1 ? batch.reportsAt : clockOn(date, usualStart)),
    briefed: told != null,
    turnBy: told?.turnBy,
    readings: readings.where((reading) => reading.at.isSameDay(date)),
  );
}

/// A guess, and shown as one until the leader says otherwise.
const usualStart = '07:00';

/// The people who are actually here.
final groupProvider = Provider.family<List<RosterEntry>, String>(
  (ref, batchId) => [
    for (final entry in ref.watch(rosterProvider(batchId)))
      if (entry.checkedIn) entry,
  ],
);

/// Open calls about somebody who is lost on a batch, latest first, each with the
/// people on the roster it is about.
final searchesProvider = Provider.family<List<({Incident call, List<RosterEntry> about})>, String>((
  ref,
  batchId,
) {
  final roster = ref.watch(rosterProvider(batchId));
  return [
    for (final call in ref.watch(visibleIncidentsProvider))
      if (call.isOpen && call.kind == IncidentKind.lost && call.batchId == batchId)
        (call: call, about: aboutOn(call, roster)),
  ];
});

/// Who is missing and has no call out for them.
final uncalledProvider = Provider.family<List<RosterEntry>, String>((ref, batchId) {
  final searches = ref.watch(searchesProvider(batchId));
  // One that names nobody may be about anybody.
  if (searches.any((search) => search.about.isEmpty)) return const [];
  final called = {
    for (final search in searches)
      for (final entry in search.about) entry.participant.id,
  };
  return [
    for (final entry in ref.watch(missingProvider(batchId)))
      if (!called.contains(entry.participant.id)) entry,
  ];
});

/// The calls of [searchesProvider] that nobody has to search for any more: the
/// last count has everyone they are about.
final endedSearchesProvider =
    Provider.family<List<({Incident call, List<RosterEntry> about})>, String>((ref, batchId) {
      final count = ref.watch(batchHeadcountsProvider(batchId)).firstOrNull;
      final missing = {
        for (final entry in ref.watch(missingProvider(batchId))) entry.participant.id,
      };
      return [
        for (final search in ref.watch(searchesProvider(batchId)))
          if (count != null &&
              !count.at.isBefore(search.call.createdAt) &&
              (search.about.isEmpty
                  ? missing.isEmpty
                  : search.about.every((entry) => !missing.contains(entry.participant.id))))
            search,
      ];
    });

/// The latest call about somebody who is still missing.
final ongoingSearchProvider = Provider.family<Incident?, String>((ref, batchId) {
  final missing = {for (final entry in ref.watch(missingProvider(batchId))) entry.participant.id};
  return ref
      .watch(searchesProvider(batchId))
      .where(
        (search) =>
            missing.isNotEmpty &&
            (search.about.isEmpty ||
                search.about.any((entry) => missing.contains(entry.participant.id))),
      )
      .firstOrNull
      ?.call;
});

/// Notes a count with [ids] among those who are there, if the last one missed
/// them. Whoever else it missed stays missing.
void countAsFound(WidgetRef ref, String batchId, Set<String> ids) {
  final missing = {for (final entry in ref.read(missingProvider(batchId))) entry.participant.id};
  if (missing.intersection(ids).isEmpty) return;
  final still = missing.difference(ids);
  ref
      .read(headcountsProvider.notifier)
      .record(
        batchId: batchId,
        here: {
          for (final entry in ref.read(groupProvider(batchId)))
            if (!still.contains(entry.participant.id)) entry.participant.id,
        },
      );
}

extension LeaderReads on WidgetRef {
  /// The health round that is due on [batchId] right now, or the one that was
  /// due [at] another time.
  HealthRound round(String batchId, {DateTime? at}) => HealthRound.at(
    at ?? watch(clockProvider)(),
    group: [for (final entry in watch(groupProvider(batchId))) entry.participant],
    readings: watch(batchHealthProvider(batchId)),
  );

  /// Where [batch] should be at this moment. Null outside its days.
  ({TrailDay day, DayTimes times, Whereabouts where})? whereabouts(Batch batch) {
    final now = watch(clockProvider)();
    final day = dayOf(watch(trekByIdProvider(batch.trekId)), batch, now);
    if (day == null) return null;
    final times = timesOf(
      day,
      now.dateOnly,
      batch,
      room: watch(roomProvider(batch.id)),
      readings: watch(batchHealthProvider(batch.id)),
    );
    return (day: day, times: times, where: Whereabouts.at(now, day, times));
  }

  /// Where a batch stands at this moment, for deciding what comes next.
  LeaderMoment moment(Batch batch) {
    final now = watch(clockProvider)();
    final here = whereabouts(batch);
    final readings = watch(batchHealthProvider(batch.id));
    final me = watch(currentUserProvider)?.id;
    final round = this.round(batch.id);
    final tomorrow = (batch.dayNumberOn(now) ?? 0) + 1;
    final missing = [for (final entry in watch(missingProvider(batch.id))) entry.participant];
    return LeaderMoment(
      now: now,
      batch: batch,
      day: here?.day,
      times: here?.times,
      where: here?.where,
      round: round,
      recheckedIds: {
        for (final one in round.people)
          if (hadSecondLook(readings, one.person.id)) one.person.id,
      },
      absent: watch(headsProvider(batch.id)) - round.people.length,
      lastCount: watch(batchHeadcountsProvider(batch.id)).firstOrNull,
      missing: missing,
      search: watch(ongoingSearchProvider(batch.id)),
      isAnyoneUncalled: watch(uncalledProvider(batch.id)).isNotEmpty,
      wasCalledFor: watch(visibleIncidentsProvider).any(
        (call) =>
            call.batchId == batch.id &&
            call.kind == IncidentKind.lost &&
            (call.aboutIds.isEmpty || missing.any((one) => call.aboutIds.contains(one.id))),
      ),
      unanswered: [
        for (final call in watch(visibleIncidentsProvider))
          if (watch(ledIdsProvider).contains(call.batchId) &&
              call.status == IncidentStatus.raised &&
              call.reporterId != me)
            call,
      ],
      isTomorrowBriefed:
          briefingFor(tomorrow, now.dateOnly.plusDays(1), watch(roomProvider(batch.id))) != null,
    );
  }
}
