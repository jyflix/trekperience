import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/json.dart';
import 'json_store.dart';
import 'store_access.dart';

/// State that is still there after a restart.
///
/// Loads itself from the [JsonStore] when it is first read and saves itself
/// whenever it changes. To move to a server, replace what these load and save;
/// the screens above will not notice.
abstract class PersistedNotifier<T> extends Notifier<T> with StoreAccess<T> {
  /// Where this state lives. Runs inside [build], so it can watch who is
  /// signed in and give each person their own key.
  String storeKey();

  /// What to start from when nothing is saved.
  T seed();

  /// Reads a saved value. Throwing falls back to [seed].
  T decode(Object json);

  Object? encode(T value);

  late StoreWriter _writer;
  late String _key;

  @override
  T build() {
    ref.watch(storeEpochProvider);
    _writer = ref.watch(storeWriterProvider);
    _key = storeKey();
    return _load() ?? seed();
  }

  /// A damaged payload must cost someone their saved list, not their app.
  T? _load() {
    try {
      final saved = _writer.read(_key);
      return saved == null ? null : decode(saved);
    } catch (_) {
      return null;
    }
  }

  @override
  set state(T next) {
    // Reading first lets a notifier that is out of date, say because someone
    // else just signed in, catch up before it is written to.
    state;
    super.state = next;
    _writer.write(_key, () => encode(next));
  }
}

/// A [PersistedNotifier] for a plain list of models.
abstract class PersistedList<E> extends PersistedNotifier<List<E>> {
  E readItem(Json json);

  Json writeItem(E item);

  @override
  List<E> decode(Object json) =>
      json is List ? readObjects(json, readItem) : throw const FormatException('Expected a list');

  @override
  Object? encode(List<E> value) => [for (final item in value) writeItem(item)];
}

/// Gathers changes and writes each key once, at the end of the microtask,
/// however often it changed: one booking touches six lists, some twice.
class StoreWriter {
  StoreWriter(this._store);

  final JsonStore _store;
  final Map<String, Object? Function()> _waiting = {};

  Object? read(String key) {
    _flush();
    return _store.read(key);
  }

  void write(String key, Object? Function() encode) {
    if (_waiting.isEmpty) scheduleMicrotask(_flush);
    _waiting[key] = encode;
  }

  /// Forgets what was about to be written along with what already was.
  Future<void> clear() {
    _waiting.clear();
    return _store.clear();
  }

  void _flush() {
    final due = {..._waiting};
    _waiting.clear();
    for (final MapEntry(:key, value: encode) in due.entries) {
      try {
        _store.write(key, encode());
      } catch (error, stack) {
        // Report it, but one value that cannot be saved must not take the
        // others down with it.
        Zone.current.handleUncaughtError(error, stack);
      }
    }
  }
}

final storeWriterProvider = Provider<StoreWriter>(
  (ref) => StoreWriter(ref.watch(jsonStoreProvider)),
);

/// Counts demo resets. Everything persisted watches it, so one step up makes
/// the whole store load itself again.
final storeEpochProvider = NotifierProvider<StoreEpoch, int>(StoreEpoch.new);

class StoreEpoch extends Notifier<int> {
  @override
  int build() => 0;

  void advance() => state++;
}
