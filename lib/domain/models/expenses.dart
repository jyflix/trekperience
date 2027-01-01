import 'dart:math' as math;

import '../json.dart';

class Expense {
  const Expense({
    required this.id,
    required this.groupId,
    required this.title,
    required this.amountInr,
    required this.paidBy,
    required this.among,
    required this.at,
    this.isPayback = false,
  });

  /// The title of a payment back, which needs no name of its own.
  static const paidBack = 'Paid back';

  final String id;

  /// Whoever shares this bill: the booking id.
  final String groupId;
  final String title;
  final int amountInr;

  /// The id of a participant on the booking: not everyone on a trip has an
  /// account, and two of them may have the same name.
  final String paidBy;

  /// The participants it is split between, the payer included if they shared
  /// it.
  final List<String> among;
  final DateTime at;

  /// Money handed back, by the one who owed it to the one who was owed, rather
  /// than something that was bought. It counts like any other bill.
  final bool isPayback;

  Expense copyWith({String? paidBy, List<String>? among}) => Expense(
    id: id,
    groupId: groupId,
    title: title,
    amountInr: amountInr,
    paidBy: paidBy ?? this.paidBy,
    among: among ?? this.among,
    at: at,
    isPayback: isPayback,
  );

  Json toJson() => {
    'id': id,
    'groupId': groupId,
    'title': title,
    'amountInr': amountInr,
    'paidBy': paidBy,
    'among': among,
    'at': writeInstant(at),
    'isPayback': isPayback,
  };

  factory Expense.fromJson(Json j) {
    final title = j.text('title'), paidBy = j.text('paidBy'), among = j.texts('among');
    return Expense(
      id: j.text('id'),
      groupId: j.text('groupId'),
      title: title,
      amountInr: j.whole('amountInr'),
      paidBy: paidBy,
      among: among,
      at: j.instant('at'),
      // Its title used to be the only thing that told one apart.
      isPayback: j.flag(
        'isPayback',
        title == paidBack && among.length == 1 && among.single != paidBy,
      ),
    );
  }
}

/// [from] hands [to] this much and they are even.
typedef Settlement = ({String from, String to, int amountInr});

/// What each of [people] is owed (positive) or owes (negative), in whole
/// rupees. Always adds up to exactly zero. People are the ids their bills use.
///
/// Shares are kept in paise, with the odd paise of each bill handed out one by
/// one, and rounded to rupees once at the end. Rounding every bill on its own
/// would let a long trip drift by several rupees.
Map<String, int> balances(List<Expense> expenses, Iterable<String> people) {
  final paise = <String, int>{for (final person in people) person: 0};
  void add(String person, int amount) => paise[person] = (paise[person] ?? 0) + amount;

  for (final (index, expense) in expenses.indexed) {
    final among = expense.among.toSet().toList();
    if (among.isEmpty) continue;
    final amount = expense.amountInr * 100;
    final share = amount ~/ among.length;
    final odd = amount % among.length;
    add(expense.paidBy, amount);
    for (var i = 0; i < among.length; i++) {
      // Starting somewhere else each time keeps the odd paise from always
      // landing on the same person.
      final isOdd = (i + index) % among.length < odd;
      add(among[i], -share - (isOdd ? 1 : 0));
    }
  }
  return _toRupees(paise);
}

/// Rounds down, then gives the missing rupees to the largest remainders, so
/// nobody is off by a rupee or more and the total is untouched.
Map<String, int> _toRupees(Map<String, int> paise) {
  final rupees = {for (final MapEntry(:key, :value) in paise.entries) key: (value / 100).floor()};
  final missing = -rupees.values.fold(0, (sum, value) => sum + value);
  final byRemainder = paise.keys.toList()
    ..sort((a, b) {
      final order = (paise[b]! % 100).compareTo(paise[a]! % 100);
      return order != 0 ? order : a.compareTo(b);
    });
  for (final person in byRemainder.take(missing)) {
    rupees[person] = rupees[person]! + 1;
  }
  return rupees;
}

/// The fewest payments that make everyone even.
///
/// Payments are saved by splitting the group into as many smaller groups as
/// possible that are even among themselves: a group of n needs n - 1. Finding
/// those is exponential, so past [_exactLimit] unsettled people it settles for
/// one group, which is at most a few payments more.
List<Settlement> settle(List<Expense> expenses, Iterable<String> people) {
  final open = [
    for (final MapEntry(:key, :value) in balances(expenses, people).entries)
      if (value != 0) (id: key, amount: value),
  ];
  if (open.isEmpty) return const [];
  return [
    for (final group in open.length > _exactLimit ? [open] : _evenGroups(open))
      ..._payWithin(group),
  ];
}

const _exactLimit = 14;

typedef _Open = ({String id, int amount});

/// Splits [open] into the largest number of groups that each add up to zero.
List<List<_Open>> _evenGroups(List<_Open> open) {
  final size = 1 << open.length;
  final sums = List.filled(size, 0);
  // groups[set]: how many even groups can be closed off while adding the
  // people of `set` one at a time. last[set]: who to add last to get there.
  final groups = List.filled(size, 0);
  final last = List.filled(size, 0);
  for (var set = 1; set < size; set++) {
    final lowest = (set & -set).bitLength - 1;
    sums[set] = sums[set & (set - 1)] + open[lowest].amount;
    var best = -1;
    for (var i = 0; i < open.length; i++) {
      if (set & (1 << i) == 0) continue;
      if (groups[set ^ (1 << i)] > best) {
        best = groups[set ^ (1 << i)];
        last[set] = i;
      }
    }
    groups[set] = best + (sums[set] == 0 ? 1 : 0);
  }

  final result = <List<_Open>>[];
  for (var set = size - 1; set != 0; set ^= 1 << last[set]) {
    if (sums[set] == 0) result.add([]);
    result.last.add(open[last[set]]);
  }
  return result;
}

/// Largest debt to largest credit until the group is even: n - 1 payments at
/// most.
List<Settlement> _payWithin(List<_Open> group) {
  final owes = [
    for (final person in group)
      if (person.amount < 0) (id: person.id, amount: -person.amount),
  ]..sort(_largestFirst);
  final owed = [
    for (final person in group)
      if (person.amount > 0) person,
  ]..sort(_largestFirst);

  final payments = <Settlement>[];
  var debtor = 0, creditor = 0;
  while (debtor < owes.length && creditor < owed.length) {
    final from = owes[debtor], to = owed[creditor];
    final amount = math.min(from.amount, to.amount);
    payments.add((from: from.id, to: to.id, amountInr: amount));
    owes[debtor] = (id: from.id, amount: from.amount - amount);
    owed[creditor] = (id: to.id, amount: to.amount - amount);
    if (owes[debtor].amount == 0) debtor++;
    if (owed[creditor].amount == 0) creditor++;
  }
  return payments;
}

int _largestFirst(_Open a, _Open b) {
  final order = b.amount.compareTo(a.amount);
  return order != 0 ? order : a.id.compareTo(b.id);
}
