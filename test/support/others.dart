import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:trekperience/data/store/guard.dart';
import 'package:trekperience/data/store/users.dart';

/// Who is acting right now on a phone of their own. Null for whoever holds this
/// one.
final _actingProvider = NotifierProvider<_Acting, String?>(_Acting.new);

class _Acting extends Notifier<String?> {
  @override
  String? build() => null;

  void be(String? id) => state = id;
}

/// Lets somebody else change the store while this phone stays with its owner,
/// as a server would.
final Override withOthers = guardProvider.overrideWith((ref) {
  final who = ref.watch(_actingProvider);
  return Guard(who == null ? ref.watch(currentUserProvider) : ref.watch(userByIdProvider(who)));
});

/// Does [act] as the person with the id [who], between two frames.
void asOther(ProviderContainer store, String who, void Function() act) {
  final acting = store.read(_actingProvider.notifier)..be(who);
  try {
    act();
  } finally {
    acting.be(null);
  }
}
