import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/session.dart';

/// What is already known about a batch that is about to be made: the trek it
/// was started from, or the week that had nothing in it.
typedef BatchSeed = ({String? trekId, DateTime? around});

const _nothing = (trekId: null, around: null);

/// Left by the screen that opens the editor, and taken by the editor.
final batchSeedProvider = NotifierProvider<BatchSeedNotifier, BatchSeed>(BatchSeedNotifier.new);

class BatchSeedNotifier extends Notifier<BatchSeed> {
  @override
  BatchSeed build() {
    ref.watch(sessionProvider.select((session) => session.userId));
    return _nothing;
  }

  void plant({String? trekId, DateTime? around}) => state = (trekId: trekId, around: around);

  void clear() => state = _nothing;
}
