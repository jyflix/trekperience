import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/kept_words.dart';
import '../../core/motion/grow.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/store/unsent.dart';

/// Where a message is written, with a few that are ready to go.
class RoomComposer extends ConsumerStatefulWidget {
  const RoomComposer({
    required this.batchId,
    required this.ready,
    required this.onSend,
    this.lines = 4,
    super.key,
  });

  final String batchId;

  /// Lines to choose from while nothing is typed.
  final List<String> ready;

  /// How far the field grows with what they write.
  final int lines;

  /// Returns false when the message could not be sent, and then it stays.
  final bool Function(String text) onSend;

  @override
  ConsumerState<RoomComposer> createState() => _RoomComposerState();
}

class _RoomComposerState extends ConsumerState<RoomComposer> {
  /// Still there after a look at the pass or the packing list.
  late final _text = KeptWords(ref.read(unsentProvider.notifier), 'room/${widget.batchId}');

  static const _edge = 18.0;

  bool get _blank => _text.text.trim().isEmpty;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    // The field keeps its focus, and with it the keyboard.
    if (!_blank && widget.onSend(_text.text)) setState(_text.clear);
  }

  void _take(String line) => setState(
    () => _text.value = TextEditingValue(
      text: line,
      selection: TextSelection.collapsed(offset: line.length),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return RoomFoot(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Grow(
            alignment: Alignment.bottomCenter,
            child: _blank && widget.ready.isNotEmpty
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: Space.pageOf(context).copyWith(top: 10),
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final line in widget.ready)
                          PickChip(label: line, picked: false, onTap: () => _take(line)),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(Space.sideOf(context), 10, Space.sideOf(context) - 6, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: widget.lines,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [LengthLimitingTextInputFormatter(500)],
                      style: Type.body.ink(context),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: const ['Write to the group', 'Write here'].firstWhere(
                          (hint) => Type.body.fitsOnALine(context, hint, box.maxWidth - 2 * _edge),
                          orElse: () => 'Write',
                        ),
                        hintMaxLines: 1,
                        filled: true,
                        fillColor: c.sunken,
                        contentPadding: const EdgeInsets.symmetric(horizontal: _edge, vertical: 12),
                        enabledBorder: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(25)),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: const BorderRadius.all(Radius.circular(25)),
                          borderSide: BorderSide(color: c.ink, width: 1.4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                RoundAction(
                  icon: Icons.arrow_upward_rounded,
                  label: 'Send',
                  size: 48,
                  active: !_blank,
                  onPressed: _blank ? null : _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The bar at the foot of the room.
class RoomFoot extends StatelessWidget {
  const RoomFoot({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.surface,
      border: Border(top: BorderSide(color: context.palette.line)),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        // A page does not lift what stands at its foot over the keyboard.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        // It is as high as what stands in it, however much room a page offers.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [child],
        ),
      ),
    ),
  );
}
