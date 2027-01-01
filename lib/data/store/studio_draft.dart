import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/studio/studio_draft.dart';
import 'personal_notifier.dart';
import 'treks.dart';

export '../../domain/studio/studio_draft.dart';

/// The listing the signed-in person is writing. There is room for one, and it
/// is saved with every change, so that neither another account nor the end of
/// the app costs anybody what they wrote.
final studioDraftProvider = NotifierProvider<StudioDraftNotifier, StudioDraft>(
  StudioDraftNotifier.new,
);

/// The same draft when there is something in it that has not been sent, or
/// null. A listing that was only opened again to be looked at is not waiting
/// for anything.
final waitingDraftProvider = Provider<StudioDraft?>((ref) {
  final draft = ref.watch(studioDraftProvider);
  final listing = switch (draft.trekId) {
    final id? => ref.watch(trekByIdProvider(id)),
    null => null,
  };
  final sent = listing == null ? const StudioDraft() : StudioDraft.of(listing);
  return draft.saysTheSameAs(sent) ? null : draft;
});

class StudioDraftNotifier extends PersonalNotifier<StudioDraft> {
  @override
  String get topic => 'listing';

  @override
  StudioDraft seed() => const StudioDraft();

  @override
  StudioDraft decode(Object json) => StudioDraft.fromJson(json as Json);

  @override
  Object? encode(StudioDraft value) => value.isBlank ? null : value.toJson();

  void change(StudioDraft Function(StudioDraft draft) next) => state = next(state);

  void go(StudioStep step) => state = state.copyWith(step: step, seen: {...state.seen, step});

  void day(int key, StudioDay Function(StudioDay day) next) => state = state.copyWith(
    days: [for (final day in state.days) day.key == key ? next(day) : day],
  );

  /// Opens a listing that was turned down, to put right what was wrong.
  void reopen(Trek trek) => state = StudioDraft.of(trek);

  /// Before the studio opens for another trek: a listing that was only looked
  /// at makes way. What waits stays.
  void makeRoom() {
    if (peek(waitingDraftProvider) == null) clear();
  }

  void put(StudioDraft draft) => state = draft;

  void clear() => state = const StudioDraft();
}
