import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'bookings.dart';
import 'guard.dart';
import 'persisted_notifier.dart';
import 'world.dart';

/// Every shared bill, newest first. Screens want [expensesForProvider].
final expensesProvider = NotifierProvider<ExpensesNotifier, List<Expense>>(ExpensesNotifier.new);

/// The bills of one booking, newest first. Feed them to `settle` with the ids of
/// the people on it.
final expensesForProvider = Provider.family<List<Expense>, String>(
  (ref, bookingId) => [
    for (final expense in ref.watch(expensesProvider))
      if (expense.groupId == bookingId) expense,
  ],
);

class ExpensesNotifier extends PersistedList<Expense> with SeededState {
  @override
  String storeKey() => 'expenses';

  @override
  List<Expense> pick(SeedWorld world) => world.expenses;

  @override
  Expense readItem(Json json) => Expense.fromJson(json);

  @override
  Json writeItem(Expense item) => item.toJson();

  @override
  List<Expense> decode(Object json) => [for (final expense in super.decode(json)) ?_byId(expense)];

  /// Bills used to name people by their full name. A name two of them share
  /// means the first, as it did then; a bill of nobody on the booking is lost.
  Expense? _byId(Expense expense) {
    final people = peek(bookingByIdProvider(expense.groupId))?.everyoneEver ?? const [];
    String? find(String who) =>
        people.where((person) => person.id == who).firstOrNull?.id ??
        people.where((person) => person.name == who).firstOrNull?.id;
    final payer = find(expense.paidBy);
    final among = {for (final who in expense.among) ?find(who)}.toList();
    return payer == null || among.isEmpty ? null : expense.copyWith(paidBy: payer, among: among);
  }

  /// Adds a bill to one of your own bookings. [groupId] is the booking's id,
  /// [paidBy] and [among] are participants on it, or were until they gave up
  /// their seat.
  Expense add({
    required String groupId,
    required String title,
    required int amountInr,
    required String paidBy,
    required List<String> among,
  }) {
    final booking = _mine(groupId);
    if (title.trim().isEmpty || amountInr <= 0 || among.isEmpty) {
      throw const StoreRefusal(
        Refusal.invalid,
        'A bill needs a name, an amount and someone to split it with.',
      );
    }
    return _add(
      booking,
      Expense(
        id: ids.next('ex'),
        groupId: groupId,
        title: title.trim(),
        amountInr: amountInr,
        paidBy: paidBy,
        among: among,
        at: now,
      ),
    );
  }

  /// Notes that [payment], one that `settle` asked for, has been made.
  Expense payBack(String groupId, Settlement payment) => _add(
    _mine(groupId),
    Expense(
      id: ids.next('ex'),
      groupId: groupId,
      title: Expense.paidBack,
      amountInr: payment.amountInr,
      paidBy: payment.from,
      among: [payment.to],
      at: now,
      isPayback: true,
    ),
  );

  Expense _add(Booking booking, Expense expense) {
    final ids = {for (final person in booking.everyoneEver) person.id};
    if (!ids.containsAll({expense.paidBy, ...expense.among})) {
      throw const StoreRefusal(
        Refusal.invalid,
        'Bills are shared between the people on the booking.',
      );
    }
    state = [expense, ...state];
    return expense;
  }

  void remove(String id) {
    final found = state.where((expense) => expense.id == id);
    if (found.isEmpty) return;
    _mine(found.first.groupId);
    state = [
      for (final expense in state)
        if (expense.id != id) expense,
    ];
  }

  Booking _mine(String bookingId) {
    guard.require(Permission.splitExpenses);
    final booking = peek(bookingByIdProvider(bookingId));
    if (booking == null || booking.userId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'You can only split the bills of your own trips.');
    }
    return booking;
  }
}
