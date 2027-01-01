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

/// The bills of one booking, newest first. Feed them to `settle` with the names
/// on the booking.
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

  /// Adds a bill to one of your own bookings. [groupId] is the booking's id.
  Expense add({
    required String groupId,
    required String title,
    required int amountInr,
    required String paidBy,
    required List<String> among,
  }) {
    _mine(groupId);
    if (title.trim().isEmpty || amountInr <= 0 || among.isEmpty) {
      throw const StoreRefusal(
        Refusal.invalid,
        'A bill needs a name, an amount and someone to split it with.',
      );
    }
    final expense = Expense(
      id: ids.next('ex'),
      groupId: groupId,
      title: title.trim(),
      amountInr: amountInr,
      paidBy: paidBy,
      among: among,
      at: now,
    );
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

  void _mine(String bookingId) {
    guard.require(Permission.splitExpenses);
    if (peek(bookingByIdProvider(bookingId))?.userId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'You can only split the bills of your own trips.');
    }
  }
}
