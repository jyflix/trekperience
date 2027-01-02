import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/gear_for.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'trip_lookup.dart';

/// What someone has chosen and typed for a trek but not paid for yet.
@immutable
class BookingDraft {
  const BookingDraft({
    this.batchId,
    this.days,
    this.iAmComing = true,
    this.myAge = 0,
    this.myBlood,
    this.others = const [],
    this.extras = const Extras(),
    this.leftOut = const {},
    this.sureOfNames = false,
    this.paidWith = 'UPI',
  });

  static const payments = ['UPI', 'Card', 'Net banking'];

  final String? batchId;

  /// The days of that batch when they picked it: an organiser can move it.
  final ({DateTime start, int count})? days;

  /// False when they book for other people only.
  final bool iAmComing;

  /// 0 until given: the profile does not know it.
  final int myAge;

  /// What they said about their blood group for this booking, "not sure"
  /// included. Null while their profile speaks for them.
  final ({String? group})? myBlood;
  final List<Participant> others;
  final Extras extras;

  /// Gear they had picked that nobody lends out for the month of the picked
  /// date. It is off the bill, and comes back with a date that calls for it.
  final Set<String> leftOut;

  /// They said that two people with the same name and age are two people.
  final bool sureOfNames;
  final String paidWith;

  BookingDraft copyWith({
    String? batchId,
    ({DateTime start, int count})? days,
    bool? iAmComing,
    int? myAge,
    ({String? group})? myBlood,
    List<Participant>? others,
    Extras? extras,
    Set<String>? leftOut,
    bool? sureOfNames,
    String? paidWith,
  }) => BookingDraft(
    batchId: batchId ?? this.batchId,
    days: days ?? this.days,
    iAmComing: iAmComing ?? this.iAmComing,
    myAge: myAge ?? this.myAge,
    myBlood: myBlood ?? this.myBlood,
    others: others ?? this.others,
    extras: extras ?? this.extras,
    leftOut: leftOut ?? this.leftOut,
    sureOfNames: sureOfNames ?? this.sureOfNames,
    paidWith: paidWith ?? this.paidWith,
  );
}

/// The draft for each trek. It stays when someone leaves to look something up,
/// so nothing has to be typed twice, and goes when they pay or sign out.
final bookingDraftProvider = NotifierProvider.family<BookingDraftNotifier, BookingDraft, String>(
  BookingDraftNotifier.new,
);

class BookingDraftNotifier extends Notifier<BookingDraft> {
  BookingDraftNotifier(this.trekId);

  final String trekId;

  @override
  BookingDraft build() {
    final myId = ref.watch(currentUserProvider.select((user) => user?.id));
    // The age they gave the last time they booked is still true, or nearly.
    for (final booking in ref.read(bookingsProvider)) {
      if (booking.userId != myId) continue;
      for (final person in booking.people) {
        if (person.isSelf) return BookingDraft(myAge: person.age);
      }
    }
    return const BookingDraft();
  }

  /// What was to be rented follows the date: another month has other nights.
  void pickBatch(String id) {
    final batch = ref.read(batchByIdProvider(id)), trek = ref.read(trekByIdProvider(trekId));
    // Whoever has a seat on one batch may have none on another.
    state = state.copyWith(
      batchId: id,
      days: batch == null ? null : (start: batch.start, count: batch.days),
      sureOfNames: state.sureOfNames && id == state.batchId,
    );
    final wanted = {...state.extras.gearIds, ...state.leftOut};
    if (batch == null || trek == null || wanted.isEmpty) return;
    final gear = gearMovedTo(trek, batch.start.month, wanted, days: batch.days);
    state = state.copyWith(
      extras: state.extras.copyWith(gearIds: gear),
      leftOut: gearLeftOut(wanted, gear),
    );
  }

  /// For when the picked batch is full or gone. Everything else stays.
  void dropBatch() => state = BookingDraft(
    iAmComing: state.iAmComing,
    myAge: state.myAge,
    myBlood: state.myBlood,
    others: state.others,
    extras: state.extras,
    leftOut: state.leftOut,
    paidWith: state.paidWith,
  );

  void setMe({required int age, String? bloodGroup}) =>
      state = state.copyWith(iAmComing: true, myAge: age, myBlood: (group: bloodGroup));

  void setComing({required bool coming}) => state = state.copyWith(iAmComing: coming);

  void add(Participant person) =>
      state = state.copyWith(others: [...state.others, person], sureOfNames: false);

  void trustNames() => state = state.copyWith(sureOfNames: true);

  void replace(int index, Participant person) =>
      state = state.copyWith(others: [...state.others]..[index] = person, sureOfNames: false);

  void removeAt(int index) => state = state.copyWith(others: [...state.others]..removeAt(index));

  void insert(int index, Participant person) => state = state.copyWith(
    others: [...state.others]..insert(math.min(index, state.others.length), person),
  );

  void setExtras(Extras extras) => state = state.copyWith(extras: extras);

  void payWith(String way) => state = state.copyWith(paidWith: way);

  /// After paying: the next booking of this trek starts afresh.
  void clear() => ref.invalidateSelf();
}

/// Everyone the draft asks a seat for. Someone who already has a seat on the
/// batch is not counted again, and nor is its leader.
final draftPeopleProvider = Provider.family<List<Participant>, String>((ref, trekId) {
  final draft = ref.watch(bookingDraftProvider(trekId));
  final me = ref.watch(currentUserProvider);
  final batchId = draft.batchId;
  final needsSeat = batchId == null || ref.watch(needsSeatProvider(batchId));
  return [
    if (me != null && draft.iAmComing && needsSeat)
      Participant(
        name: me.name,
        age: draft.myAge,
        phone: me.phone,
        bloodGroup: draft.myBlood == null ? me.bloodGroup : draft.myBlood!.group,
        isSelf: true,
      ),
    ...draft.others,
  ];
});

/// The batch in the draft, as long as it can still be booked for the days that
/// were picked.
final draftBatchProvider = Provider.family<Batch?, String>((ref, trekId) {
  final (id, days) = ref.watch(
    bookingDraftProvider(trekId).select((draft) => (draft.batchId, draft.days)),
  );
  for (final batch in ref.watch(openBatchesForProvider(trekId))) {
    if (batch.id == id && (start: batch.start, count: batch.days) == days) return batch;
  }
  return null;
});

/// What still keeps a group of people from being booked.
enum PeopleGap { nobody, seats, myAge, adult, twice }

/// The first thing to put right about [people], or null when they can go.
/// [already] have a seat on the same batch.
PeopleGap? gapIn(
  List<Participant> people, {
  required int seatsLeft,
  List<Participant> already = const [],
}) {
  if (people.isEmpty) return PeopleGap.nobody;
  if (people.length > seatsLeft) return PeopleGap.seats;
  if (people.any((person) => person.isSelf && person.age <= 0)) return PeopleGap.myAge;
  final minors = people.where((person) => person.age < adultAge);
  if (minors.isNotEmpty && minors.length == people.length) return PeopleGap.adult;
  return namesakeIn(people, already) == null ? null : PeopleGap.twice;
}

/// [gapIn] for the people and the batch of a draft. Names they have looked at
/// twice are no gap.
final draftGapProvider = Provider.family<PeopleGap?, String>((ref, trekId) {
  final batch = ref.watch(draftBatchProvider(trekId));
  if (batch == null) return null;
  final gap = gapIn(
    ref.watch(draftPeopleProvider(trekId)),
    seatsLeft: ref.watch(seatsLeftProvider(batch.id)),
    already: ref.watch(myPeopleOnProvider(batch.id)),
  );
  final sure = ref.watch(bookingDraftProvider(trekId).select((draft) => draft.sureOfNames));
  return gap == PeopleGap.twice && sure ? null : gap;
});

/// How many of them would have to walk with somebody grown up.
int minorsIn(Iterable<Participant> people) =>
    people.where((person) => person.age > 0 && person.age < adultAge).length;
