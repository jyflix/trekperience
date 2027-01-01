import '../core/util/format.dart';
import '../data/live/position_source.dart';
import '../domain/dates.dart';

/// Where a phone was, in words that cannot be taken for where it is. An hour
/// alone says nothing when it was the hour of another day.
extension FixWords on Fix {
  /// Five decimals are about a metre.
  String get coordinates => '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';

  /// "within 12 m", "within 2.3 km".
  String get within => positionWithin(accuracyM.ceil());

  /// "3 days ago, at 6:40 pm on Wed, 6 Jan".
  String foundWhen(DateTime now) => positionWhen(at, now);

  /// "12 min ago", and nothing while it is as good as now.
  String? ago(DateTime now) => ageAt(now) < const Duration(minutes: 2) ? null : _ago(at, now);
}

/// "within 12 m", for a vagueness that was kept in whole metres.
String positionWithin(int metres) => metres <= 0
    ? 'how exact is not known'
    : metres < 1000
    ? 'within $metres m'
    : 'within ${Format.km(metres / 1000)}';

/// "just now, at 6:40 pm", "3 days ago, at 6:40 pm on Wed, 6 Jan".
String positionWhen(DateTime at, DateTime now) => [
  '${_ago(at, now)}, at ${Format.time(at)}',
  if (!at.isSameDay(now)) 'on ${Format.day(at)}',
].join(' ');

/// Days are counted here for as long as it takes, where [Format.ago] turns to
/// the date.
String _ago(DateTime at, DateTime now) {
  final days = at.daysUntil(now);
  return days < 7 ? Format.ago(at, now) : '$days days ago';
}
