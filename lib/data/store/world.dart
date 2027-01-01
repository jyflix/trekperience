import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/dates.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'clock.dart';
import 'persisted_notifier.dart';

/// The moment the demo world is built around.
///
/// Until somebody changes something, the world is made afresh on every launch,
/// which keeps "on the trail today" true. The first change fixes the moment for
/// good: a list that has not been saved yet still has to match the ones that
/// have.
class WorldAnchor {
  WorldAnchor(this._writer, this.at, {required this._held});

  static const _key = 'world';

  final StoreWriter _writer;
  final DateTime at;
  bool _held;

  void hold() {
    if (_held) return;
    _held = true;
    _writer.write(_key, () => writeInstant(at));
  }

  static DateTime? _saved(StoreWriter writer) {
    try {
      return DateTime.parse(writer.read(_key)! as String).toLocal();
    } catch (_) {
      return null;
    }
  }
}

final worldAnchorProvider = Provider<WorldAnchor>((ref) {
  ref.watch(storeEpochProvider);
  final writer = ref.watch(storeWriterProvider);
  final saved = WorldAnchor._saved(writer);
  return WorldAnchor(writer, saved ?? ref.watch(clockProvider)(), held: saved != null);
});

final seedWorldProvider = Provider<SeedWorld>(
  (ref) => seedWorld(ref.watch(worldAnchorProvider).at),
);

/// How many days ago the demo world was made. Worth offering a reset once it is
/// more than a few: by then the batch "on the trail today" is long home.
final worldAgeProvider = Provider<int>(
  (ref) => ref.watch(worldAnchorProvider).at.daysUntil(ref.watch(clockProvider)()),
);

/// State that everyone on this phone shares and that the demo world fills to
/// begin with.
mixin SeededState<T> on PersistedNotifier<T> {
  /// This notifier's share of the world.
  T pick(SeedWorld world);

  @override
  T seed() => pick(peek(seedWorldProvider));

  @override
  set state(T next) {
    super.state = next;
    peek(worldAnchorProvider).hold();
  }
}
