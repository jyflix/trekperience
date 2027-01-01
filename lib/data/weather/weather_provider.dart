import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../domain/dates.dart';
import '../../domain/json.dart';
import '../store/clock.dart';
import '../store/persisted_notifier.dart';
import '../store/settings.dart';
import '../store/treks.dart';
import 'open_meteo.dart';
import 'seasonal.dart';
import 'weather.dart';

/// Tests replace this so that nothing goes out.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// The weather on a trek, by trek id. Null for a trek that does not exist.
///
/// It never fails: without a forecast there is the last one saved on this
/// phone, as long as it still covers today, and after that the seasonal
/// estimate. [WeatherReport.source] and `fetchedAt` say which, and screens must
/// show them.
///
/// To ask again, `ref.invalidate(weatherProvider(id))` or
/// `ref.refresh(weatherProvider(id).future)`.
final weatherProvider = FutureProvider.family<WeatherReport?, String>((ref, trekId) async {
  // Only where the mountain is matters: a new review must not fetch weather.
  ref.watch(
    trekByIdProvider(trekId)
        .select((trek) => (trek?.high.lat, trek?.high.lng, trek?.high.altitudeM)),
  );
  final trek = ref.read(trekByIdProvider(trekId));
  if (trek == null) return null;
  ref.watch(storeEpochProvider);
  final mayAsk = ref.watch(settingsProvider.select((settings) => settings.liveWeather));
  final clock = ref.read(clockProvider);
  final now = clock();
  if (!mayAsk) return seasonalEstimate(trek, now);

  // Coming back after a while deserves fresh weather, whether to a screen or to
  // the whole app: home stays open underneath everything, often for days.
  void freshen(DateTime then) {
    if (then.difference(now) <= const Duration(minutes: 30) && then.isSameDay(now)) return;
    scheduleMicrotask(() {
      if (ref.mounted) ref.invalidateSelf();
    });
  }

  ref
    ..onResume(() => freshen(clock()))
    ..listen(clockProvider, (_, clock) => freshen(clock()));

  final store = ref.read(storeWriterProvider);
  final key = 'weather.$trekId';
  try {
    final report = await OpenMeteoClient(ref.read(httpClientProvider))
        .forecast(trek.high, now: now);
    store.write(key, report.toJson);
    return report;
  } catch (_) {
    return _saved(store, key, now) ?? seasonalEstimate(trek, now);
  }
});

/// The last forecast that arrived, without the days that have passed. Older
/// than two days it is no better than the season.
WeatherReport? _saved(StoreWriter store, String key, DateTime now) {
  try {
    final json = store.read(key);
    if (json is! Json) return null;
    final report = WeatherReport.fromJson(json);
    final age = now.difference(report.fetchedAt);
    if (age.isNegative || age > const Duration(days: 2)) return null;
    final ahead = [
      for (final day in report.days)
        if (!day.date.isBefore(now.dateOnly)) day,
    ];
    if (ahead.isEmpty) return null;
    final isFresh = age < const Duration(hours: 3) && ahead.first.date.isSameDay(now);
    return WeatherReport(
      now: isFresh ? report.now : ahead.first.at(now),
      days: ahead,
      source: report.source,
      fetchedAt: report.fetchedAt,
    );
  } catch (_) {
    return null;
  }
}
