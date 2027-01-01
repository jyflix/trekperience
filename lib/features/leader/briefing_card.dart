import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'today_parts.dart' show initialsOf;

/// The note as the group will read it. When it goes up, a pin drops on it.
class BriefingCard extends StatefulWidget {
  const BriefingCard({
    required this.text,
    required this.author,
    required this.role,
    required this.state,
    required this.isPinned,
    super.key,
  });

  final String text;
  final String author;
  final Role role;

  /// Under the name: whether anybody has it yet.
  final String state;
  final bool isPinned;

  @override
  State<BriefingCard> createState() => _BriefingCardState();
}

class _BriefingCardState extends State<BriefingCard> with SingleTickerProviderStateMixin {
  late final _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: widget.isPinned ? 1 : 0,
  );

  @override
  void didUpdateWidget(BriefingCard old) {
    super.didUpdateWidget(old);
    if (old.isPinned == widget.isPinned) return;
    if (!widget.isPinned || Motion.reduced(context)) {
      _drop.value = widget.isPinned ? 1 : 0;
      return;
    }
    _drop.forward(from: 0).then((_) => Haptics.strike());
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final lines = widget.text.split('\n');
    final card = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 30),
            child: Row(
              children: [
                Avatar(initials: initialsOf(widget.author), role: widget.role, size: 38),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.author, style: Type.smallStrong.ink(context)),
                      Text(widget.state, style: Type.small.soft(context)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final (i, line) in lines.indexed)
            Padding(
              padding: EdgeInsets.only(bottom: i == lines.length - 1 ? 0 : 7),
              child: Text(line, style: (i == 0 ? Type.heading : Type.body).ink(context)),
            ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _drop,
      child: card,
      builder: (context, child) {
        // The pin falls for two thirds of the time, then the paper gives a little.
        final fall = Motion.descend.transform(clamp01(_drop.value / .62));
        final give = clamp01((_drop.value - .62) / .38);
        final dip = give <= 0 || give >= 1 ? 0.0 : (1 - give) * (give * 4).clamp(0, 1) * .012;
        return Transform.scale(
          scale: 1 - dip,
          alignment: Alignment.topRight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              child!,
              if (_drop.value > 0)
                Positioned(
                  right: 14,
                  top: lerp(-90, 14, fall),
                  child: Opacity(
                    opacity: clamp01(_drop.value * 4),
                    child: Transform.scale(
                      scale: lerp(2, 1, fall),
                      child: Icon(Icons.push_pin_rounded, size: 27, color: c.danger),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
