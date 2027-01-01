import 'dart:math' as math;

import '../../domain/domain.dart';
import '../catalog/gear_data.dart';
import '../catalog/lessons_data.dart';
import '../catalog/training_data.dart';
import 'batches.dart';
import 'moments.dart';
import 'people.dart';

/// Packed items, by person and trek.
typedef PackingByTrek = Map<(String userId, String trekId), Packing>;

/// What Ananya has packed for her next trek: about a third, and one thing that
/// is on nobody's list but hers.
PackingByTrek seedPacking(SeedBatches batches, List<Trek> treks) {
  final next = batches.next;
  final trek = treks.firstWhere((trek) => trek.id == next.trekId);
  final list = PackingList.forTrek(trek, next.start.month, gearCatalog);
  return {
    (DemoAccounts.member, trek.id): Packing(
      packed: {for (final item in list.take(list.length ~/ 3)) item.id, 'my-chivda'},
      custom: const [CustomItem(id: 'my-chivda', name: "Aaji's chivda")],
    ),
  };
}

/// Ananya is a week and a half into the plan.
Map<String, Set<String>> seedTraining() => {
  DemoAccounts.member: {
    for (final session in [for (final week in trainingPlan.take(2)) ...week.sessions].take(4))
      session.id,
  },
};

/// Two lessons done, one of them with a mistake.
Map<String, Map<String, int>> seedLessons() => {
  DemoAccounts.member: {
    for (final (index, lesson) in lessons.take(2).indexed)
      lesson.id: math.max(1, lesson.quiz.length - index),
  },
};

/// Treks Ananya has her eye on: none she has walked or booked, and those coming
/// into season first.
Map<String, Set<String>> seedSaved(
  Moments when,
  List<Trek> treks,
  List<Booking> bookings,
  List<TrekLog> logs,
) {
  const her = DemoAccounts.member;
  final known = {
    for (final booking in bookings)
      if (booking.userId == her) booking.trekId,
    for (final log in logs)
      if (log.userId == her) log.trekId,
  };
  int monthsAway(Trek trek) =>
      [for (final month in trek.bestMonths) (month - when.now.month) % 12].fold(12, math.min);
  final wished =
      [
        for (final trek in treks)
          if (trek.days >= 2 && !known.contains(trek.id)) trek,
      ]..sort((a, b) {
        final order = monthsAway(a).compareTo(monthsAway(b));
        return order != 0 ? order : a.id.compareTo(b.id);
      });
  return {
    her: {for (final trek in wished.take(4)) trek.id},
  };
}

/// The bills Ananya and her brother have run up before leaving.
List<Expense> seedExpenses(Moments when, SeedBatches batches, List<Booking> bookings) {
  final booking = bookings.firstWhere(
    (booking) => booking.userId == DemoAccounts.member && booking.batchId == batches.next.id,
  );
  final names = [for (final person in booking.people) person.name];
  final (me, brother) = (names.first, names.last);
  return [
    for (final (index, (title, amount, paidBy, among, at)) in [
      ('Dry fruits and ORS', 640, brother, names, when.at(1, 19, 30)),
      ('Wool socks for Tejas', 450, me, [brother], when.at(3, 18, 5)),
      ('Train tickets', 2860, me, names, when.at(14, 21, 40)),
    ].indexed)
      Expense(
        id: 'ex-${index + 1}',
        groupId: booking.id,
        title: title,
        amountInr: amount,
        paidBy: paidBy,
        among: among,
        at: at,
      ),
  ];
}
