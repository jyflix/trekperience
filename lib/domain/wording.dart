/// Numbers and dates as they appear in sentences the store writes: notices,
/// hints and audit lines. Screens have their own formatters in `core/util`.
library;

import 'package:intl/intl.dart';

import 'dates.dart';

final _indian = NumberFormat.decimalPattern('en_IN');
final _shortDate = DateFormat('d MMM');

/// "₹1,24,500"
String rupees(int amount) => '₹${_indian.format(amount)}';

/// "3,810 m"
String metres(int altitude) => '${_indian.format(altitude)}\u00a0m';

/// "14 Jan"
String shortDate(DateTime date) => _shortDate.format(date);

/// "from 7 to 11 Jan", "from 30 Jan to 3 Feb", or "on 7 Jan" when it is one day.
String daysInWords(DateTime first, DateTime last) => first.isSameDay(last)
    ? 'on ${shortDate(first)}'
    : first.month == last.month && first.year == last.year
    ? 'from ${first.day} to ${shortDate(last)}'
    : 'from ${shortDate(first)} to ${shortDate(last)}';

/// What somebody typed, ready to stand between other sentences: with a capital
/// in front and a full stop behind.
String asSentence(String typed) {
  final trimmed = typed.trim();
  if (trimmed.isEmpty) return trimmed;
  final words = '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  return RegExp(r'[.!?…]$').hasMatch(words) ? words : '$words.';
}

/// "1 seat", "3 seats"
String counted(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';
