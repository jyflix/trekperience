import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../catalog/holidays_data.dart';
import 'clock.dart';
import 'settings.dart';

/// The long weekends of the next twelve months for someone who gives this many
/// days of leave each time.
final longWeekendsProvider = Provider.family<List<Break>, int>((ref, leave) {
  final today = ref.watch(todayProvider);
  final until = today.plusDays(365);
  return [
    for (final free in longWeekends(
      today: today,
      holidays: holidaysFrom(today),
      leave: leave,
      worksSaturdays: ref.watch(settingsProvider.select((s) => s.worksSaturdays)),
    ))
      if (free.from.isBefore(until)) free,
  ];
});
