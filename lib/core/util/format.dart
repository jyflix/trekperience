import 'package:intl/intl.dart';

import '../../domain/dates.dart';

/// Numbers and dates, written the way they are read in India.
abstract final class Format {
  static final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  static final _number = NumberFormat.decimalPattern('en_IN');

  /// ₹12,500
  static String inr(num v) => _inr.format(v);

  /// ₹1.2 L, ₹3.4 Cr. For tiles and axes, not for anything being paid.
  static String inrShort(num v) {
    if (v >= 1e7) return '₹${_short(v / 1e7)} Cr';
    if (v >= 1e5) return '₹${_short(v / 1e5)} L';
    if (v >= 1e3) return '₹${_short(v / 1e3)}K';
    return inr(v);
  }

  static String _short(num v) =>
      v >= 100 || v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  static String count(num v) => _number.format(v);

  static const metresToFeet = 3.28084;

  static num altitudeValue(num metres, {required bool feet}) =>
      feet ? (metres * metresToFeet / 10).round() * 10 : metres.round();

  /// 3,810 m or 12,500 ft. The unit stays on the line of its number.
  static String altitude(num metres, {bool feet = false}) =>
      '${count(altitudeValue(metres, feet: feet))}\u00a0${feet ? 'ft' : 'm'}';

  static String km(num v) => '${kmValue(v)}\u00a0km';

  /// 20 or 4.6, for where the unit stands by itself.
  static String kmValue(num v) =>
      v == v.roundToDouble() || v >= 100 ? '${v.round()}' : v.toStringAsFixed(1);

  /// −9°, with a real minus.
  static String degrees(num celsius) {
    final whole = celsius.round();
    return '${whole < 0 ? '−' : ''}${whole.abs()}°';
  }

  /// −9 °C, for a sentence.
  static String celsius(num value) => '${degrees(value).replaceFirst('°', '')}\u00a0°C';

  /// "snow, lakes and forest"
  static String list(List<String> words, [String last = 'and']) => words.length < 2
      ? words.join()
      : '${words.take(words.length - 1).join(', ')} $last ${words.last}';

  /// "week 2" at the start of a line: "Week 2".
  static String capital(String text) =>
      text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

  /// "Forest entry permit" inside a sentence: "forest entry permit". Names and
  /// short forms, like "Inner Line Permit" and "KFDC", stay as they are.
  static String inSentence(String name) =>
      name.length > 1 &&
          name[1] == name[1].toLowerCase() &&
          name[1] != ' ' &&
          !name.contains(RegExp('[a-z] [A-Z]'))
      ? '${name[0].toLowerCase()}${name.substring(1)}'
      : name;

  static String greeting(DateTime now) => switch (now.hour) {
    >= 4 && < 12 => 'Good morning',
    >= 12 && < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  static String days(int n) => n == 1 ? '1 day' : '$n days';

  static String plural(int n, String one, [String? many]) =>
      '${count(n)} ${n == 1 ? one : many ?? '${one}s'}';

  /// Sat, 9 Jan
  static String day(DateTime d) => DateFormat('EEE, d MMM').format(d);

  /// Saturday 9 January
  static String fullDay(DateTime d) => DateFormat('EEEE d MMMM').format(d);

  /// 9 Jan 2027
  static String date(DateTime d) => DateFormat('d MMM y').format(d);

  /// 9-14 Jan, or 28 Jan - 2 Feb
  static String range(DateTime a, DateTime b) => a.month == b.month && a.year == b.year
      ? (a.day == b.day
            ? DateFormat('d MMM').format(a)
            : '${a.day}–${DateFormat('d MMM').format(b)}')
      : '${DateFormat('d MMM').format(a)} – ${DateFormat('d MMM').format(b)}';

  /// 6:30 am
  static String time(DateTime d) => DateFormat('h:mm a').format(d).toLowerCase();

  static String month(int m) => const [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ][m - 1];

  static String monthShort(int m) => month(m).substring(0, 3);

  /// just now, 12 min ago, 3 h ago, yesterday, 4 days ago, 9 Jan
  static String ago(DateTime then, DateTime now) {
    final d = now.difference(then);
    // Once a night lies in between, people count days and not hours.
    final days = then.daysUntil(now);
    if (d.inSeconds < 60) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    if (days == 1) return 'yesterday';
    if (days < 7) return '$days days ago';
    return then.year == now.year ? DateFormat('d MMM').format(then) : date(then);
  }

  /// 1 h 24 min
  static String duration(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    if (h == 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  /// 01:24:09
  static String clock(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  static String monthList(List<int> months) {
    if (months.isEmpty) return 'No fixed season';
    if (months.length == 12) return 'All year';
    // Walk the year as a circle so Dec-Apr reads as one run.
    final set = months.toSet();
    final starts = [
      for (final m in months)
        if (!set.contains(m == 1 ? 12 : m - 1)) m,
    ]..sort();
    return [
      for (final s in starts)
        () {
          var e = s;
          while (set.contains(e % 12 + 1) && e % 12 + 1 != s) {
            e = e % 12 + 1;
          }
          return s == e ? monthShort(s) : '${monthShort(s)}–${monthShort(e)}';
        }(),
    ].join(', ');
  }
}
