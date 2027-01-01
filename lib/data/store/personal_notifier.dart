import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'persisted_notifier.dart';
import 'session.dart';

/// State that belongs to whoever is signed in: their saved treks, their
/// packing. Each account has its own copy, and so does someone who is only
/// looking around.
abstract class PersonalNotifier<T> extends PersistedNotifier<T> {
  /// What this is a list of. Becomes the first half of the key.
  String get topic;

  /// The account this state belongs to, or "guest".
  late String owner;

  @override
  String storeKey() {
    owner = ref.watch(sessionProvider.select((session) => session.userId)) ?? 'guest';
    return '$topic.$owner';
  }
}

/// A personal set of ids. Empty to begin with unless [seed] says otherwise.
abstract class PersonalIds extends PersonalNotifier<Set<String>> {
  @override
  Set<String> decode(Object json) => {...(json as List).cast<String>()};

  @override
  Object encode(Set<String> value) => [...value];

  void flip(String id) => state = state.contains(id) ? state.difference({id}) : {...state, id};
}
