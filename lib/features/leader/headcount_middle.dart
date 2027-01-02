import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';

/// How many have been seen, and towards the end who is still to come.
class NameMiddle extends StatelessWidget {
  const NameMiddle({
    required this.seen,
    required this.total,
    required this.room,
    required this.closed,
    required this.left,
    super.key,
  });

  final int seen, total;
  final Size room;
  final bool closed;
  final List<Participant> left;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // With large letters the stones themselves have to do.
    final isRoomy = MediaQuery.textScalerOf(context).scale(1) < 1.2;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: room.width, maxHeight: room.height),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (closed)
              Icon(Icons.check_rounded, size: 54, color: c.good)
            else
              RollingNumber(
                seen,
                style: Type.figure(84).copyWith(color: c.ink),
                semanticsLabel: '$seen of $total seen',
                duration: Motion.base,
              ),
            Text(
              closed ? 'All $total' : 'of $total seen',
              style: (closed ? Type.title : Type.heading).soft(context),
              textAlign: TextAlign.center,
            ),
            if (!closed && seen > 0 && left.length <= 2 && isRoomy) ...[
              const SizedBox(height: 10),
              Text(
                'Where ${left.length == 1 ? 'is' : 'are'} '
                '${nameList([for (final person in left) person.name.split(' ').first])}?',
                style: Type.bodyStrong.ink(context),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A button as large as the ring leaves room for. The whole ring counts too.
class TapMiddle extends StatelessWidget {
  const TapMiddle({
    required this.taps,
    required this.total,
    required this.width,
    required this.onTap,
    super.key,
  });

  final int taps, total;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final over = taps > total;
    return Pressable(
      onTap: onTap,
      // Two thumbs in turn overlap.
      everyFinger: true,
      depth: .06,
      label: 'Count one more. $taps of $total',
      name: 'Count one more',
      focusRadius: BorderRadius.circular(width),
      child: Container(
        width: width,
        height: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: over ? c.dangerWash : c.sunken, shape: BoxShape.circle),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RollingNumber(
                  taps,
                  style: Type.figure(84).copyWith(color: over ? c.danger : c.ink),
                  duration: Motion.base,
                ),
                Text(
                  over ? 'But only $total\nchecked in' : 'of $total',
                  textAlign: TextAlign.center,
                  style: Type.heading.copyWith(color: over ? c.danger : c.inkSoft),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
