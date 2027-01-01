import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

var _next = 0;

Expense _bill(int amount, String paidBy, List<String> among) => Expense(
  id: 'ex-${_next++}',
  groupId: 'bk',
  title: 'Bill',
  amountInr: amount,
  paidBy: paidBy,
  among: among,
  at: DateTime(2026),
);

void main() {
  const trio = ['Ananya', 'Tejas', 'Imran'];

  test('splits one bill', () {
    expect(settle([_bill(900, 'Ananya', trio)], trio), [
      (from: 'Imran', to: 'Ananya', amountInr: 300),
      (from: 'Tejas', to: 'Ananya', amountInr: 300),
    ]);
  });

  test('has nothing to settle when everyone is even', () {
    expect(settle(const [], trio), isEmpty);
    expect(settle([for (final name in trio) _bill(300, name, trio)], trio), isEmpty);
    expect(
      settle([
        _bill(450, 'Ananya', const ['Ananya']),
      ], trio),
      isEmpty,
    );
  });

  test('can pay for others without sharing', () {
    expect(
      settle([
        _bill(450, 'Ananya', const ['Tejas']),
      ], trio),
      [(from: 'Tejas', to: 'Ananya', amountInr: 450)],
    );
  });

  test('does not drift when many bills do not divide evenly', () {
    final bills = [for (var i = 0; i < 30; i++) _bill(100, trio[i % 3], trio)];
    expect(balances(bills, trio), {'Ananya': 0, 'Tejas': 0, 'Imran': 0});
  });

  test('uses the fewest payments when the group falls into even halves', () {
    final bills = [
      _bill(100, 'B', const ['A']),
      _bill(70, 'D', const ['C']),
      _bill(30, 'F', const ['E']),
    ];
    expect(settle(bills, const ['A', 'B', 'C', 'D', 'E', 'F']), hasLength(3));
  });

  test('always reconciles, over random groups and bills', () {
    final random = Random(42);
    for (var round = 0; round < 300; round++) {
      final people = [for (var i = 0; i < 2 + random.nextInt(8); i++) 'P$i'];
      final bills = [
        for (var i = 0; i < random.nextInt(12); i++)
          _bill(
            1 + random.nextInt(5000),
            people[random.nextInt(people.length)],
            ([...people]..shuffle(random)).take(1 + random.nextInt(people.length)).toList(),
          ),
      ];
      final owed = balances(bills, people);
      expect(owed.values.fold(0, (sum, amount) => sum + amount), 0);

      final payments = settle(bills, people);
      final after = {...owed};
      for (final (:from, :to, :amountInr) in payments) {
        expect(amountInr, greaterThan(0));
        expect(from, isNot(to));
        after[from] = after[from]! + amountInr;
        after[to] = after[to]! - amountInr;
      }
      expect(after.values, everyElement(0), reason: 'round $round');
      final unsettled = owed.values.where((amount) => amount != 0).length;
      expect(payments.length, lessThanOrEqualTo(max(0, unsettled - 1)));

      // Nobody is more than a rupee away from their exact share.
      for (final person in people) {
        var exact = 0.0;
        for (final bill in bills) {
          if (bill.paidBy == person) exact += bill.amountInr;
          if (bill.among.contains(person)) exact -= bill.amountInr / bill.among.length;
        }
        expect((owed[person]! - exact).abs(), lessThan(1.5), reason: 'round $round, $person');
      }
    }
  });

  test('copes with a crowd', () {
    final crowd = [for (var i = 0; i < 40; i++) 'P$i'];
    final bills = [
      for (var i = 0; i < 40; i++) _bill(137 + 11 * i, crowd[i], crowd.sublist(0, 1 + i)),
    ];
    final payments = settle(bills, crowd);
    expect(payments.length, lessThan(40));
  });
}
