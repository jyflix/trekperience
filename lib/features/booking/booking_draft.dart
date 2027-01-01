import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'trip_lookup.dart';

/// What someone has chosen and typed for a trek but not paid for yet.
@immutable
class BookingDraft {
  const BookingDraft({
    this.batchId,
    this.iAmComing = true,
    this.myAge = 0,
    this.myBlood,
    this.others = const [],
    this.extras = const Extras(),
    this.paidWith = 'UPI',
  });

  static const payments = ['UPI', 'Card', 'Net banking'];

  final String? batchId;

  /// False when they book for other people only.
  final bool iAmComing;

  /// 0 until given: the profile does not know it.
  final int myAge;

  /// What they said about their blood group for this booking, "not sure"
  /// included. Null while their profile speaks for them.
  final ({String? group})? myBlood;
  final List<Participant> others;
  final Extras extras;
  final String paidWith;

  BookingDraft copyWith({
    String? batchId,
    bool? iAmComing,
    int? myAge,
    ({String? group})? myBlood,
    List<Participant>? others,
    Extras? extras,
    String? paidWith,
  }) => BookingDraft(
    batchId: batchId ?? this.batchId,
    iAmComing: iAmComing ?? this.iAmComing,
    myAge: myAge ?? this.myAge,
    myBlood: myBlood ?? this.myBlood,
    others: others ?? this.others,
    extras: extras ?? this.extras,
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

  void pickBatch(String id) => state = state.copyWith(batchId: id);

  /// For when the picked batch is full or gone. Everything else stays.
  void dropBatch() => state = BookingDraft(
    iAmComing: state.iAmComing,
    myAge: state.myAge,
    myBlood: state.myBlood,
    others: state.others,
    extras: state.extras,
    paidWith: state.paidWith,
  );

  void setMe({required int age, String? bloodGroup}) =>
      state = state.copyWith(iAmComing: true, myAge: age, myBlood: (group: bloodGroup));

  void setComing({required bool coming}) => state = state.copyWith(iAmComing: coming);

  void add(Participant person) => state = state.copyWith(others: [...state.others, person]);

  void replace(int index, Participant person) =>
      state = state.copyWith(others: [...state.others]..[index] = person);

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
/// batch is not counted again.
final draftPeopleProvider = Provider.family<List<Participant>, String>((ref, trekId) {
  final draft = ref.watch(bookingDraftProvider(trekId));
  final me = ref.watch(currentUserProvider);
  final batchId = draft.batchId;
  final hasSeat = batchId != null && ref.watch(ownSeatProvider(batchId)) != null;
  return [
    if (me != null && draft.iAmComing && !hasSeat)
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

/// The batch in the draft, as long as it can still be booked.
final draftBatchProvider = Provider.family<Batch?, String>((ref, trekId) {
  final id = ref.watch(bookingDraftProvider(trekId).select((draft) => draft.batchId));
  for (final batch in ref.watch(openBatchesForProvider(trekId))) {
    if (batch.id == id) return batch;
  }
  return null;
});

/// What still keeps a group of people from being booked.
enum PeopleGap { nobody, seats, myAge, adult }

/// An adult, as far as booking goes.
const adultAge = 18;

/// The first thing to put right about [people], or null when they can go.
PeopleGap? gapIn(List<Participant> people, {required int seatsLeft}) {
  if (people.isEmpty) return PeopleGap.nobody;
  if (people.length > seatsLeft) return PeopleGap.seats;
  if (people.any((person) => person.isSelf && person.age <= 0)) return PeopleGap.myAge;
  final minors = people.where((person) => person.age < adultAge);
  return minors.isNotEmpty && minors.length == people.length ? PeopleGap.adult : null;
}

/// How many of them would have to walk with somebody grown up.
int minorsIn(Iterable<Participant> people) =>
    people.where((person) => person.age > 0 && person.age < adultAge).length;
