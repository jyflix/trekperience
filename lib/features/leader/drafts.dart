import '../../data/store/personal_notifier.dart';
import '../../domain/json.dart';

/// Work a leader has begun and not finished, by what it belongs to: a count, a
/// check, a briefing. A call in the middle of it costs nothing, also when the
/// phone closes the app meanwhile. Another account on this phone does not find
/// it.
abstract class Drafts<D> extends PersonalNotifier<Map<String, D>> {
  /// How long one is kept after it was last touched.
  Duration get keptFor;

  DateTime touchedAt(D draft);

  D read(Json json);

  Json write(D draft);

  @override
  Map<String, D> seed() => const {};

  @override
  Map<String, D> decode(Object json) => _recent({
    for (final MapEntry(:key, :value) in (json as Json).entries)
      if (value is Json) key: read(value),
  });

  /// Nothing at all once the last one is finished.
  @override
  Object? encode(Map<String, D> value) => value.isEmpty
      ? null
      : {for (final MapEntry(:key, value: draft) in value.entries) key: write(draft)};

  void put(String key, D draft) => state = _recent({...state, key: draft});

  void drop(String key) {
    if (state.containsKey(key)) state = {...state}..remove(key);
  }

  Map<String, D> _recent(Map<String, D> drafts) => {
    for (final MapEntry(:key, :value) in drafts.entries)
      if (now.difference(touchedAt(value)) < keptFor) key: value,
  };
}
