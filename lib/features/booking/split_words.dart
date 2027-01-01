import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';
import 'trip_words.dart';

/// Money handed back is kept as a bill of its own with this name, paid by the
/// one who owed it for the one who was owed. That is all it takes to bring two
/// people level, and it leaves a trace of who paid whom.
const paidBack = 'Paid back';

extension Payback on Expense {
  /// Whether this is money handed back rather than something that was bought.
  bool get isPayback => title == paidBack && among.length == 1 && among.single != paidBy;
}

/// What to call the people on a booking among themselves: first names, and the
/// whole name for those who share one. The signed-in person is [you].
class Nicknames {
  Nicknames(Iterable<Participant> people)
    : you = people.where((person) => person.isSelf).firstOrNull?.name,
      _short = {
        for (final person in people)
          person.name:
              people.where((other) => firstName(other.name) == firstName(person.name)).length > 1
              ? person.name
              : firstName(person.name),
      };

  /// The full name of whoever holds the phone. Null when they only booked for
  /// others.
  final String? you;
  final Map<String, String> _short;

  String of(String name) => _short[name] ?? name;

  /// "You" at the start of a line, "you" inside one.
  String start(String name) => name == you ? 'You' : of(name);
  String inside(String name) => name == you ? 'you' : of(name);
}

/// Who [expense] is for: "for both of you", "for Tejas", "for all 4 of you".
String amongWords(Expense expense, Nicknames names, int everyone) {
  final among = expense.among.toSet();
  if (among.length == everyone && everyone > 1) {
    final us = names.you == null ? 'them' : 'you';
    return everyone == 2 ? 'for both of $us' : 'for all $everyone of $us';
  }
  return 'for ${namesOf([for (final name in among) names.inside(name)], show: 3)}';
}

/// What one of [heads] people pays of [amountInr]: "₹320 each". Shares that do
/// not divide evenly are kept to the paisa and only rounded at the very end.
String eachWords(int amountInr, int heads) => amountInr % heads == 0
    ? '${Format.inr(amountInr ~/ heads)} each'
    : 'about ${Format.inr((amountInr / heads).round())} each';

/// The bills of a trip as a message for the group.
String splitMessage(Trip trip, List<Expense> bills) {
  final names = Nicknames([for (final p in trip.booking.people) p.copyWith(isSelf: false)]);
  final people = [for (final person in trip.booking.people) person.name];
  final bought = [
    for (final bill in bills.reversed)
      if (!bill.isPayback) bill,
  ];
  final back = [
    for (final bill in bills.reversed)
      if (bill.isPayback) bill,
  ];
  final open = settle(bills, people);
  return [
    'Shared bills, ${trip.trek.name}, ${trip.batch.dates}',
    '',
    for (final bill in bought)
      '${bill.title}: ${Format.inr(bill.amountInr)}, paid by ${names.of(bill.paidBy)}, for '
          '${namesOf([for (final name in bill.among) names.of(name)], show: 20)}',
    'Together ${Format.inr(totalOf(bills))}',
    if (back.isNotEmpty) ...[
      '',
      for (final bill in back)
        '${names.of(bill.paidBy)} has paid ${names.of(bill.among.single)} '
            '${Format.inr(bill.amountInr)}',
    ],
    '',
    if (open.isEmpty)
      'Everyone is even.'
    else ...[
      'To get even:',
      for (final payment in open)
        '${names.of(payment.from)} pays ${names.of(payment.to)} ${Format.inr(payment.amountInr)}',
    ],
  ].join('\n');
}

/// What was spent together, money handed back left out.
int totalOf(List<Expense> bills) =>
    bills.where((bill) => !bill.isPayback).fold(0, (sum, bill) => sum + bill.amountInr);
