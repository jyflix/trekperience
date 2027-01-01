import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/journal.dart';
import '../../data/store/personal_notifier.dart';
import '../../domain/domain.dart';

/// Treks whose stamp this person has already watched land.
final seenStampsProvider = NotifierProvider<SeenStampsNotifier, Set<String>>(
  SeenStampsNotifier.new,
);

class SeenStampsNotifier extends PersonalIds {
  @override
  String get topic => 'seenStamps';

  @override
  Set<String> seed() => const {};

  void markSeen(Iterable<String> trekIds) => state = {...state, ...trekIds};
}

/// Stamps waiting to be struck, newest first.
///
/// Someone who opens their passport for the first time gets the newest only:
/// nobody wants to sit through their whole history.
final freshStampsProvider = Provider<List<Stamp>>((ref) {
  final stamps = ref.watch(passportProvider).stamps;
  final seen = ref.watch(seenStampsProvider);
  return seen.isEmpty
      ? stamps.take(1).toList()
      : [
          for (final stamp in stamps)
            if (!seen.contains(stamp.trekId)) stamp,
        ];
});
