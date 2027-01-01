import '../../common/samples.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';
import 'trip_words.dart';

/// What to call the people on a booking among themselves, by their id: first
/// names, the whole name for those who share one, and a number for those who
/// share that too. The signed-in person is [you].
class Nicknames {
  Nicknames(List<Participant> people)
    : you = people.where((person) => person.isSelf).firstOrNull?.id,
      _short = {
        for (final (i, person) in people.indexed)
          person.id: switch (people.take(i).where((other) => other.name == person.name).length) {
            > 0 && final before => '${person.name} ${before + 1}',
            _
                when people
                        .where((other) => firstName(other.name) == firstName(person.name))
                        .length >
                    1 =>
              person.name,
            _ => firstName(person.name),
          },
      };

  /// Whoever holds the phone. Null when they only booked for others.
  final String? you;
  final Map<String, String> _short;

  String of(String id) => _short[id] ?? 'somebody';

  /// "You" at the start of a line, "you" inside one.
  String start(String id) => id == you ? 'You' : of(id);
  String inside(String id) => id == you ? 'you' : of(id);
}

/// Whose bills these are: everybody on the booking, and whoever has given up
/// their seat since but is still in one of the [bills].
List<Participant> sharersOf(Booking booking, List<Expense> bills) {
  final named = {
    for (final bill in bills) ...{bill.paidBy, ...bill.among},
  };
  return [
    ...booking.people,
    for (final seat in booking.former)
      if (named.contains(seat.person.id)) seat.person,
  ];
}

/// What the people on [booking] still have to give each other.
int openIn(Booking booking, List<Expense> bills) => settle(bills, [
  for (final person in sharersOf(booking, bills)) person.id,
]).fold(0, (sum, payment) => sum + payment.amountInr);

/// Who [expense] is for: "for both of you", "for Tejas", "for all 4 of you".
String amongWords(Expense expense, Nicknames names, int everyone) {
  final among = expense.among.toSet();
  if (among.length == everyone && everyone > 1) {
    final us = names.you == null ? 'them' : 'you';
    return everyone == 2 ? 'for both of $us' : 'for all $everyone of $us';
  }
  return 'for ${namesOf([for (final id in among) names.inside(id)], show: 3)}';
}

/// What one of [heads] people pays of [amountInr]: "₹320 each". Shares that do
/// not divide evenly are kept to the paisa and only rounded at the very end.
String eachWords(int amountInr, int heads) => amountInr % heads == 0
    ? '${Format.inr(amountInr ~/ heads)} each'
    : 'about ${Format.inr((amountInr / heads).round())} each';

/// The bills of a trip as a message for the group.
String splitMessage(Trip trip, List<Expense> bills) {
  final sharers = sharersOf(trip.booking, bills);
  final names = Nicknames([for (final p in sharers) p.copyWith(isSelf: false)]);
  final people = [for (final person in sharers) person.id];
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
          '${namesOf([for (final id in bill.among) names.of(id)], show: 20)}',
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
    '',
    sampleTripNote,
  ].join('\n');
}

/// What was spent together, money handed back left out.
int totalOf(List<Expense> bills) =>
    bills.where((bill) => !bill.isPayback).fold(0, (sum, bill) => sum + bill.amountInr);
