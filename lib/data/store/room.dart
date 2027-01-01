import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'batches.dart';
import 'bookings.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'store_access.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// The group chat of one batch, oldest first. Empty for anyone who is not in
/// the room.
final roomProvider = NotifierProvider.family<RoomNotifier, List<RoomMessage>, String>(
  RoomNotifier.new,
);

/// Whether the signed-in person belongs in a batch's room: they have a seat on
/// it, lead it or organise it.
final isInRoomProvider = Provider.family<bool, String>((ref, batchId) {
  if (ref.watch(runsBatchProvider(batchId))) return true;
  final me = ref.watch(currentUserProvider);
  return me != null &&
      ref
          .watch(batchBookingsProvider(batchId))
          .any((booking) => booking.userId == me.id && !booking.isCancelled);
});

class RoomNotifier extends Notifier<List<RoomMessage>> with StoreAccess {
  RoomNotifier(this.batchId);

  final String batchId;

  @override
  List<RoomMessage> build() => [
    // Admins may look in, since reports about a batch end up with them.
    if (ref.watch(isInRoomProvider(batchId)) || ref.watch(guardProvider).can(Permission.moderate))
      for (final message in ref.watch(roomMessagesProvider))
        if (message.batchId == batchId) message,
  ];

  RoomMessage send(String text) => _write(text);

  RoomMessage _write(String text, {Briefing? briefing}) {
    final me = guard.requireActive();
    if (!peek(isInRoomProvider(batchId))) {
      throw const StoreRefusal(Refusal.notYours, 'Only people on this batch can write here.');
    }
    if (text.trim().isEmpty) {
      throw const StoreRefusal(Refusal.invalid, 'Write something first.');
    }
    final message = RoomMessage(
      id: ids.next('rm'),
      batchId: batchId,
      authorId: me.id,
      text: text.trim(),
      at: now,
      briefing: briefing,
    );
    peek(roomMessagesProvider.notifier).put(message);
    return message;
  }

  /// Writes [text] at the top of the room, where it takes the place of the pinned
  /// messages in [insteadOf]. [briefing] says which day it is about, if it is the
  /// plan for one.
  RoomMessage sendPinned(String text, {Iterable<String> insteadOf = const [], Briefing? briefing}) {
    _mayPin();
    final message = _write(text, briefing: briefing);
    for (final old in state) {
      if (old.pinned && insteadOf.contains(old.id)) pin(old.id);
    }
    pin(message.id);
    return state.firstWhere((other) => other.id == message.id);
  }

  /// Pins a message to the top of the room, or unpins it. For the leader and
  /// the organiser. Everyone who booked gets a notice of a new pin.
  void pin(String messageId) {
    _mayPin();
    final found = state.where((message) => message.id == messageId);
    if (found.isEmpty) return;
    final message = found.first.copyWith(pinned: !found.first.pinned);
    peek(roomMessagesProvider.notifier).put(message);
    if (!message.pinned) return;

    final batch = peek(batchByIdProvider(batchId));
    final trek = batch == null ? null : peek(trekByIdProvider(batch.trekId));
    final readers = {
      for (final booking in peek(batchBookingsProvider(batchId)))
        if (!booking.isCancelled) booking.userId,
    };
    for (final userId in readers) {
      peek(noticesProvider.notifier).send(
        to: userId,
        kind: NoticeKind.batch,
        title: '${trek?.name ?? 'Your batch'}: a note from ${me.firstName}',
        body: message.text,
        route: Routes.room(batchId),
      );
    }
  }

  void _mayPin() {
    guard.require(Permission.briefBatch);
    if (!peek(runsBatchProvider(batchId))) {
      throw const StoreRefusal(Refusal.notYours, 'Only the leader and the organiser can pin here.');
    }
  }
}

/// The messages of every room in one list. Use [roomProvider].
final roomMessagesProvider = NotifierProvider<RoomMessagesNotifier, List<RoomMessage>>(
  RoomMessagesNotifier.new,
);

class RoomMessagesNotifier extends PersistedList<RoomMessage> with SeededState {
  @override
  String storeKey() => 'rooms';

  @override
  List<RoomMessage> pick(SeedWorld world) => world.messages;

  @override
  RoomMessage readItem(Json json) => RoomMessage.fromJson(json);

  @override
  Json writeItem(RoomMessage item) => item.toJson();

  /// For [BatchesNotifier]: what [authorId] pinned in the room of [batchId]
  /// comes down, since they no longer speak for the batch. It stays in the chat.
  void takeDown(String batchId, String authorId) {
    bool isTheirs(RoomMessage message) =>
        message.pinned && message.batchId == batchId && message.authorId == authorId;
    if (!state.any(isTheirs)) return;
    state = [
      for (final message in state) isTheirs(message) ? message.copyWith(pinned: false) : message,
    ];
  }

  /// For [RoomNotifier]: adds a message, or replaces the one with its id.
  void put(RoomMessage message) {
    final known = state.any((other) => other.id == message.id);
    state = [
      for (final other in state) other.id == message.id ? message : other,
      if (!known) message,
    ];
  }
}
