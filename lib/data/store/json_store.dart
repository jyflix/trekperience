import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the app keeps its state between launches: one JSON value per key.
///
/// Reads are synchronous so that screens never have to show a spinner for data
/// that is already on the phone.
abstract interface class JsonStore {
  /// The saved value, or null when there is none. May throw on a damaged one.
  Object? read(String key);

  /// Saves [json] under [key]; null removes it.
  void write(String key, Object? json);

  Future<void> clear();
}

/// Keeps everything in memory. For tests and previews.
class MemoryJsonStore implements JsonStore {
  /// [raw] holds encoded JSON, which lets a test start from a damaged store.
  MemoryJsonStore([Map<String, String> raw = const {}]) : raw = {...raw};

  /// Encoded rather than live objects, so that anything which would not survive
  /// a real restart fails here too.
  final Map<String, String> raw;

  @override
  Object? read(String key) => switch (raw[key]) {
    final text? => jsonDecode(text),
    null => null,
  };

  @override
  void write(String key, Object? json) {
    if (json == null) {
      raw.remove(key);
    } else {
      raw[key] = jsonEncode(json);
    }
  }

  @override
  Future<void> clear() async => raw.clear();
}

/// Keeps everything in the phone's preferences.
class PrefsJsonStore implements JsonStore {
  PrefsJsonStore._(this._prefs);

  /// Opens what was saved. A phone that will not hand it over, because the file
  /// is damaged or storage is blocked, still gets an app that starts: it then
  /// remembers things only until it is closed.
  static Future<JsonStore> open() async {
    try {
      return PrefsJsonStore._(
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        ),
      );
    } on Object catch (error) {
      debugPrint('Saved data could not be opened, nothing will be kept: $error');
      return MemoryJsonStore();
    }
  }

  /// Marks our keys: on iOS the same space also holds the system's.
  static const _prefix = 'trek.';

  final SharedPreferencesWithCache _prefs;

  @override
  Object? read(String key) => switch (_prefs.getString('$_prefix$key')) {
    final text? => jsonDecode(text),
    null => null,
  };

  /// The cache is up to date as soon as this returns. A disk write that fails
  /// is not worth stopping anyone for, so its error is dropped.
  @override
  void write(String key, Object? json) =>
      (json == null
              ? _prefs.remove('$_prefix$key')
              : _prefs.setString('$_prefix$key', jsonEncode(json)))
          .ignore();

  @override
  Future<void> clear() => Future.wait([
    for (final key in _prefs.keys)
      if (key.startsWith(_prefix)) _prefs.remove(key),
  ]);
}

/// Overridden at start-up with an open [PrefsJsonStore], or with a
/// [MemoryJsonStore] in tests.
final jsonStoreProvider = Provider<JsonStore>(
  (ref) => throw UnimplementedError('Override jsonStoreProvider'),
);
