import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/choice_sheet.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/room.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'pinned_note.dart';
import 'room_bubble.dart';
import 'room_composer.dart';
import 'room_facts.dart';
import 'room_gate.dart';
import 'room_words.dart';

/// Where a batch talks: the facts of the day, the leader's note, and what
/// everybody has written.
class BatchRoomScreen extends ConsumerWidget {
  const BatchRoomScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(batchByIdProvider(batchId));
    final trek = ref.watch(trekByIdProvider(batch?.trekId ?? ''));
    final inside =
        ref.watch(isInRoomProvider(batchId)) || ref.watch(guardProvider).can(Permission.moderate);
    if (batch == null || trek == null || !inside) return RoomGate(batchId);
    return _Room(batch: batch, trek: trek);
  }
}

class _Room extends ConsumerStatefulWidget {
  const _Room({required this.batch, required this.trek});

  final Batch batch;
  final Trek trek;

  @override
  ConsumerState<_Room> createState() => _RoomState();
}

class _RoomState extends ConsumerState<_Room> {
  final _scroll = ScrollController();

  /// Written since the room was opened, and those of them that have risen.
  final _sent = <String>{}, _risen = <String>{};

  /// What someone chose for the facts. Null leaves it to the size of the phone.
  bool? _factsOpen;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _send(String text) {
    final message = attempt(
      context,
      () => ref.read(roomProvider(widget.batch.id).notifier).send(text),
    );
    if (message == null) return false;
    Haptics.land();
    setState(() => _sent.add(message.id));
    _scroll.glideTo(0, curve: Motion.ascend);
    return true;
  }

  Future<void> _more(RoomMessage message, {required bool mayPin}) => showChoices(
    context,
    title: 'This message',
    choices: [
      if (mayPin)
        SheetChoice(
          icon: message.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          title: message.pinned ? 'Take it off the top' : 'Pin it for everyone',
          detail: message.pinned
              ? 'It stays in the room.'
              : 'It hangs at the top, and everyone who booked gets a notice.',
          then: () => _pin(message),
        ),
      SheetChoice(icon: Icons.copy_rounded, title: 'Copy the text', then: () => _copy(message)),
    ],
  );

  Future<void> _pin(RoomMessage message) async {
    // Once the sheet is out of the way, so that they see it go up.
    await Future<void>.delayed(Motion.base);
    if (!mounted) return;
    final room = roomProvider(widget.batch.id);
    // The other one who may pin here can have done it meanwhile.
    if (!ref.read(room).any((now) => now.id == message.id && now.pinned == message.pinned)) return;
    attemptDo(context, () => ref.read(room.notifier).pin(message.id));
  }

  Future<void> _copy(RoomMessage message) async {
    await Clipboard.setData(ClipboardData(text: message.text));
    if (mounted) showToast(context, 'Copied.', icon: Icons.check_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final Batch(:id) = widget.batch;
    final messages = ref.watch(roomProvider(id));
    final me = ref.watch(currentUserProvider);
    final today = ref.watch(todayProvider);
    final runsIt = ref.watch(runsBatchProvider(id));
    final inside = ref.watch(isInRoomProvider(id));
    final mayPin = runsIt && ref.watch(guardProvider).can(Permission.briefBatch);
    final lines = RoomLine.of(messages);
    final notes = <Note>[
      for (final message in messages.reversed)
        if (message.pinned)
          (
            id: message.id,
            by: ref.watch(userByIdProvider(message.authorId))?.name ?? 'The leader',
            text: message.text,
            at: message.at,
          ),
    ];

    final keyboard = MediaQuery.viewInsetsOf(context).bottom, typing = keyboard > 0;
    final height = MediaQuery.sizeOf(context).height;
    final letters = MediaQuery.textScalerOf(context).scale(1);
    final room = height / letters;
    // With a keyboard on a small phone, what people write comes before the rest.
    final cramped = typing && (height - keyboard) / letters < 400;
    final factsOpen = !typing && (_factsOpen ?? room > 600);

    return Scaffold(
      body: _Decks(
        board: _Board(
          title: widget.trek.name,
          detail: stageWords(widget.batch, today),
          factsOpen: factsOpen,
          onFacts: typing ? null : () => setState(() => _factsOpen = !factsOpen),
          facts: RoomFacts(batch: widget.batch, trek: widget.trek),
          note: cramped
              ? null
              : notes.isNotEmpty
              ? PinnedNote(notes: notes, roomy: room > 600 && !typing)
              : mayPin && messages.isNotEmpty
              ? Text(
                  'Tap a message to pin it up here for everyone.',
                  style: Type.small.soft(context),
                )
              : null,
        ),
        messages: Align(
          alignment: Alignment.topCenter,
          child: ListView.builder(
            controller: _scroll,
            reverse: true,
            shrinkWrap: true,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: Space.pageOf(context).copyWith(top: 4, bottom: 16),
            itemCount: lines.length + 1,
            itemBuilder: (context, i) {
              if (i == lines.length) return _Opening(empty: lines.isEmpty);
              final line = lines[lines.length - 1 - i], message = line.message;
              final justSent = _sent.contains(message.id);
              final bubble = RoomBubble(
                line,
                key: ValueKey(message.id),
                mine: message.authorId == me?.id,
                today: today,
                justSent: justSent && i == 0,
                tapOpens: mayPin,
                onMore: () => _more(message, mayPin: mayPin),
              );
              return justSent
                  ? SentRise(
                      key: ValueKey(message.id),
                      isNew: _risen.add(message.id),
                      child: bubble,
                    )
                  : bubble;
            },
          ),
        ),
        foot: inside && !(me?.suspended ?? true)
            ? RoomComposer(
                batchId: widget.batch.id,
                ready: cramped
                    ? const []
                    : quickReplies(widget.batch, ref.read(clockProvider)(), runsIt: runsIt),
                lines: cramped ? 2 : 4,
                onSend: _send,
              )
            : _ReadOnly(paused: me?.suspended ?? false),
      ),
    );
  }
}

/// One under another, without ever running out of the screen. The foot has as
/// much as it wants, the board is cut short when the keyboard takes the rest, and
/// the messages get what is left.
class _Decks extends StatelessWidget {
  const _Decks({required this.board, required this.messages, required this.foot});

  final Widget board, messages, foot;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
    delegate: _DeckPlan(),
    children: [
      LayoutId(id: _Deck.messages, child: messages),
      LayoutId(
        id: _Deck.board,
        child: SingleChildScrollView(child: board),
      ),
      LayoutId(id: _Deck.foot, child: foot),
    ],
  );
}

enum _Deck { messages, board, foot }

class _DeckPlan extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final wide = BoxConstraints.tightFor(width: size.width);
    // Asked without a limit, as in a column: given one, it would fill the page.
    final foot = layoutChild(_Deck.foot, wide).height;
    final left = math.max(0.0, size.height - foot);
    final board = layoutChild(_Deck.board, wide.copyWith(maxHeight: left)).height;
    layoutChild(_Deck.messages, BoxConstraints.tight(Size(size.width, left - board)));
    positionChild(_Deck.board, Offset.zero);
    positionChild(_Deck.messages, Offset(0, board));
    positionChild(_Deck.foot, Offset(0, left));
  }

  @override
  bool shouldRelayout(_DeckPlan old) => false;
}

/// The upper part of the room, which stays while the messages move.
class _Board extends StatelessWidget {
  const _Board({
    required this.title,
    required this.detail,
    required this.facts,
    required this.factsOpen,
    required this.onFacts,
    required this.note,
  });

  final String title;
  final String detail;
  final Widget facts;
  final bool factsOpen;

  /// Null while there is no room for them.
  final VoidCallback? onFacts;
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final back = ModalRoute.canPopOf(context) ?? false;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: Space.pageOf(context).copyWith(top: 7, bottom: 7),
              child: Row(
                children: [
                  if (back) ...[
                    RoundAction(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: SnugText(title, style: Type.title.ink(context)),
                          ),
                          Text(detail, style: Type.small.soft(context)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  RoundAction(
                    icon: factsOpen ? Icons.keyboard_arrow_up_rounded : Icons.info_outline_rounded,
                    label: factsOpen
                        ? 'Hide the meeting point and the leader'
                        : 'Show the meeting point and the leader',
                    onPressed: onFacts,
                  ),
                ],
              ),
            ),
            Grow(child: factsOpen ? facts : const SizedBox(width: double.infinity)),
            if (note case final note?)
              Padding(padding: Space.pageOf(context).copyWith(top: 2, bottom: 14), child: note),
          ],
        ),
      ),
    );
  }
}

/// The first thing in the room, above all messages.
class _Opening extends StatelessWidget {
  const _Opening({required this.empty});

  final bool empty;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(24, empty ? 40 : 18, 24, 0),
    child: Column(
      children: [
        if (empty) ...[
          Text(
            'Nobody has written yet',
            textAlign: TextAlign.center,
            style: Type.title.ink(context),
          ),
          const SizedBox(height: 8),
          Text(
            'Say when you reach, or ask who wants to share a cab.',
            textAlign: TextAlign.center,
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 18),
        ],
        Text(
          'The batch, its leader and the organiser read this room. An admin may look in when '
          'something is reported. In this demo, what you write stays on this phone.',
          textAlign: TextAlign.center,
          style: Type.small.soft(context),
        ),
      ],
    ),
  );
}

class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.paused});

  final bool paused;

  @override
  Widget build(BuildContext context) => RoomFoot(
    child: Padding(
      padding: Space.pageOf(context).copyWith(top: 14, bottom: 4),
      child: Text(
        paused
            ? 'Your account is paused, so you can read but not write.'
            : 'You can read this room as an admin. Only the batch writes here.',
        textAlign: TextAlign.center,
        style: Type.small.soft(context),
      ),
    ),
  );
}
