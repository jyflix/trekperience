import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../util/format.dart';

/// Asks for one day.
///
/// The toolkit's calendar is an American one: it starts on Sunday and writes
/// "Sat, Jan 16". Everything else here says "Sat, 16 Jan" and starts a week on
/// Monday, and a calendar read a column off is a trek missed by a day.
Future<DateTime?> pickDay(
  BuildContext context, {
  required String question,
  required DateTime from,
  required DateTime until,
  required DateTime today,
  DateTime? picked,
}) => showDatePicker(
  context: context,
  initialDate: picked ?? today,
  firstDate: from,
  lastDate: until,
  currentDate: today,
  helpText: question,
  builder: (context, child) => Localizations.override(
    context: context,
    delegates: const [IndianDates.delegate],
    // Above this the picker cuts off its own date.
    child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
  ),
);

/// Dates as they are written here: day, month, year.
class IndianDates extends DefaultMaterialLocalizations {
  const IndianDates();

  static const LocalizationsDelegate<MaterialLocalizations> delegate = _IndianDatesDelegate();

  /// Monday.
  @override
  int get firstDayOfWeekIndex => 1;

  @override
  String get dateHelpText => 'dd/mm/yyyy';

  @override
  String formatCompactDate(DateTime date) =>
      '${'${date.day}'.padLeft(2, '0')}/${'${date.month}'.padLeft(2, '0')}/'
      '${'${date.year}'.padLeft(4, '0')}';

  @override
  DateTime? parseCompactDate(String? inputString) {
    final parts = [...?inputString?.split('/').map((part) => int.tryParse(part.trim()))];
    if (parts case [final int day, final int month, final int year] when year >= 1) {
      final date = DateTime(year, month, day);
      // The 31st of June rolls over into July. It was never a date.
      if (date.day == day && date.month == month) return date;
    }
    return null;
  }

  @override
  String formatShortDate(DateTime date) => Format.date(date);

  @override
  String formatMediumDate(DateTime date) => Format.day(date);

  @override
  String formatFullDate(DateTime date) => '${Format.fullDay(date)} ${date.year}';

  @override
  String formatShortMonthDay(DateTime date) => Format.range(date, date);
}

class _IndianDatesDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _IndianDatesDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) => SynchronousFuture(const IndianDates());

  @override
  bool shouldReload(_IndianDatesDelegate old) => false;
}
