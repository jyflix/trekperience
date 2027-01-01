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

/// The batches they have led, latest first.
final pastBatchesProvider = Provider<List<Batch>>(
  (ref) => [
    for (final batch in ref.watch(myBatchesProvider).reversed)
      if (batch.status == BatchStatus.completed) batch,
  ],
);

/// The batch they are out with, the one that starts today, or one that is over
/// and still has to be closed.
final currentBatchProvider = Provider<Batch?>((ref) {
  final today = ref.watch(todayProvider);
  for (final batch in ref.watch(ledBatchesProvider)) {
    if (batch.status == BatchStatus.onTrail || today.daysUntil(batch.start) <= 0) return batch;
  }
  return null;
});

/// The one after that.
final nextBatchProvider = Provider<Batch?>((ref) {
  final current = ref.watch(currentBatchProvider);
  for (final batch in ref.watch(ledBatchesProvider)) {
    if (batch.id != current?.id) return batch;
  }
  return null;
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

/// The batch that passes are read for: the one on the Roster tab when people can
/// be checked in to it, which matters when the batch before was never closed.
final scannedBatchProvider = Provider<Batch?>((ref) {
  final shown = ref.watch(shownBatchProvider);
  final isOut =
      shown != null &&
      !shown.isOver &&
      (shown.status == BatchStatus.onTrail || ref.watch(todayProvider).daysUntil(shown.start) <= 0);
  return isOut ? shown : ref.watch(currentBatchProvider);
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
    final missingIds = {for (final person in missing) person.id};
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
      searches: [
        for (final search in watch(searchesProvider(batch.id)))
          if (search.about.isEmpty ||
              search.about.any((entry) => missingIds.contains(entry.participant.id)))
            search.call,
      ],
      unanswered: [
        for (final call in watch(visibleIncidentsProvider))
          if (call.batchId == batch.id &&
              call.status == IncidentStatus.raised &&
              call.reporterId != me)
            call,
      ],
      isTomorrowBriefed:
          briefingFor(tomorrow, now.dateOnly.plusDays(1), watch(roomProvider(batch.id))) != null,
    );
  }
}
