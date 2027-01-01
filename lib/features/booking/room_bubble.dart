import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/person.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'room_words.dart';

/// One message. What others wrote stands on the left with their cap, your own
/// on the right.
class RoomBubble extends ConsumerWidget {
  const RoomBubble(
    this.line, {
    required this.mine,
    required this.today,
    required this.onMore,
    required this.tapOpens,
    this.justSent = false,
    super.key,
  });

  final RoomLine line;
  final bool mine;
  final DateTime today;

  /// Opens what can be done with the message.
  final VoidCallback onMore;

  /// Whether a tap is enough for that, or it takes a long press.
  final bool tapOpens;

  /// Written since the room was opened.
  final bool justSent;

  static const _cap = 34.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final RoomLine(:message, :opens, :closes) = line;
    final author = ref.watch(userByIdProvider(message.authorId));
    final role = switch (author?.role) {
      final role? when role != Role.member && role != Role.explorer => role.label,
      _ => null,
    };
    const round = Radius.circular(18), tight = Radius.circular(5);
    final bubble = Semantics(
      button: tapOpens,
      hint: 'Hold for more',
      child: GestureDetector(
        onTap: tapOpens ? onMore : null,
        onLongPress: () {
          Haptics.tap();
          onMore();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
          decoration: BoxDecoration(
            color: mine ? c.sunWash : c.surface,
            borderRadius: BorderRadius.only(
              topLeft: mine || opens ? round : tight,
              topRight: !mine || opens ? round : tight,
              bottomLeft: mine ? round : tight,
              bottomRight: mine ? tight : round,
            ),
          ),
          child: Text(message.text, style: Type.body.ink(context)),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (line.opensDay)
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                dayWords(message.at, today),
                textAlign: TextAlign.center,
                style: Type.smallStrong.soft(context),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(top: opens ? 10 : 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!mine) ...[
                SizedBox(
                  width: _cap,
                  child: opens
                      ? Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: ExcludeSemantics(
                            child: PersonAvatar(message.authorId, size: _cap),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 9),
              ] else
                const SizedBox(width: 52),
              Expanded(
                child: Column(
                  crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    if (!mine && opens)
                      Padding(
                        padding: const EdgeInsets.only(left: 2, bottom: 4),
                        child: Text.rich(
                          TextSpan(
                            text: author?.name ?? 'Someone who has left',
                            style: Type.smallStrong.ink(context),
                            children: [
                              if (role != null)
                                TextSpan(text: '  $role', style: Type.small.soft(context)),
                            ],
                          ),
                        ),
                      ),
                    bubble,
                    if (closes || message.pinned || justSent)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(3, 4, 3, 0),
                        child: Text(
                          [
                            Format.time(message.at),
                            if (message.pinned) 'pinned',
                            if (justSent) 'kept on this phone, in this demo',
                          ].join(', '),
                          style: Type.caption.soft(context),
                        ),
                      ),
                  ],
                ),
              ),
              if (!mine) const SizedBox(width: 30),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lets a message that has just been written rise out of the line it was
/// written in.
class SentRise extends StatefulWidget {
  const SentRise({required this.isNew, required this.child, super.key});

  /// False when it has risen before and only scrolls back into view.
  final bool isNew;
  final Widget child;

  @override
  State<SentRise> createState() => _SentRiseState();
}

class _SentRiseState extends State<SentRise> with SingleTickerProviderStateMixin {
  late final _rise = AnimationController(vsync: this, duration: Motion.settle);
  late final _curve = CurvedAnimation(parent: _rise, curve: Motion.ascend);

  @override
  void initState() {
    super.initState();
    widget.isNew ? _rise.forward() : _rise.value = 1;
  }

  @override
  void dispose() {
    _curve.dispose();
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? widget.child
      : SizeTransition(
          sizeFactor: _curve,
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _curve,
            builder: (_, child) => Transform.scale(
              scale: .72 + .28 * _curve.value,
              alignment: Alignment.bottomRight,
              child: child,
            ),
            child: widget.child,
          ),
        );
}
