/// Numbers and dates as they appear in sentences the store writes: notices,
/// hints and audit lines. Screens have their own formatters in `core/util`.
library;

import 'package:intl/intl.dart';

final _indian = NumberFormat.decimalPattern('en_IN');
final _shortDate = DateFormat('d MMM');

/// "₹1,24,500"
String rupees(int amount) => '₹${_indian.format(amount)}';

/// "3,810 m"
String metres(int altitude) => '${_indian.format(altitude)} m';

/// "14 Jan"
String shortDate(DateTime date) => _shortDate.format(date);

/// "1 seat", "3 seats"
String counted(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';
