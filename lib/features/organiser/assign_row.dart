import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'text_action.dart';

/// A batch with a place for its leader.
class AssignRow extends StatelessWidget {
  const AssignRow({
    required this.departure,
    required this.leader,
    required this.daysAway,
    required this.free,
    required this.candidate,
    required this.clash,
    required this.over,
    required this.chosen,
    required this.slotKey,
    required this.onTap,
    this.arriving = false,
    this.onUndo,
    super.key,
  });

  final Departure departure;
  final AppUser? leader;
  final int daysAway;

  /// How many leaders could take it.
  final int free;

  /// Whoever is in the hand or picked on the bench.
  final AppUser? candidate;

  /// Why [candidate] cannot come, in words.
  final String? clash;

  /// The candidate hangs right above this row.
  final bool over;

  /// Tapped, and waiting for a leader to be tapped.
  final bool chosen;
  final GlobalKey slotKey;
  final VoidCallback onTap;

  /// The leader is still in the air, so the place stays empty for a moment.
  final bool arriving;

  /// Takes back what was done on this visit.
  final VoidCallback? onUndo;

  static const slot = 54.0;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final d = departure, who = candidate;
    final already = who != null && leader?.id == who.id;
    final welcome = who != null && clash == null && !already;
    final (words, color) = switch (who) {
      null when leader == null && free == 0 => ('Nobody is free', c.warn),
      null when leader == null => (Format.plural(free, 'leader free', 'leaders free'), c.inkSoft),
      null => ('${leader!.firstName} leads', c.inkSoft),
      _ when already => ('${who.firstName} leads this one', c.inkSoft),
      _ when clash != null => (clash!, c.warn),
      _ when leader != null => ('${who.firstName} instead of ${leader!.firstName}', c.good),
      _ => ('${who.firstName} is free', c.good),
    };
    final when = d.isOut
        ? ', on the trail'
        : daysAway > 0
        ? ', ${whenInWords(daysAway)}'
        : '';
    final people = d.sold == 0 ? 'No bookings' : Format.plural(d.sold, 'person', 'people');
    return Pressable(
      onTap: onTap,
      depth: .015,
      selected: chosen,
      focusRadius: Corners.cardAll,
      label:
          '${d.trek.name}, ${d.dates}$when. $people. '
          '${leader == null ? 'No leader yet. ' : ''}$words',
      child: AnimatedContainer(
        duration: Motion.quick,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
        decoration: BoxDecoration(
          color: over && welcome
              ? c.goodWash
              : chosen
              ? c.surface
              : c.surface.withValues(alpha: 0),
          borderRadius: Corners.cardAll,
          border: Border.all(color: chosen ? c.ink : c.ink.withValues(alpha: 0), width: 1.5),
        ),
        child: AnimatedOpacity(
          duration: Motion.quick,
          opacity: who != null && clash != null ? .62 : 1,
          child: Row(
            children: [
              _Slot(
                key: slotKey,
                leader: arriving ? null : leader,
                ghost: welcome ? who : null,
                over: over && welcome,
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.trek.name, style: Type.bodyStrong.ink(context)),
                    Text('${d.dates}$when', style: Type.small.soft(context)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          // Somebody in the hand makes their own clash or
                          // freedom the only thing to read.
                          if (who == null) TextSpan(text: '$people  ·  ', style: Type.small),
                          TextSpan(
                            text: words,
                            style: Type.smallStrong.copyWith(color: color),
                          ),
                        ],
                      ),
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
              if (onUndo != null && who == null) ...[
                const SizedBox(width: 6),
                TextAction(label: 'Undo', onTap: onUndo!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A dashed ring that somebody is missing from.
class _Slot extends StatelessWidget {
  const _Slot({required this.leader, required this.ghost, required this.over, super.key});

  final AppUser? leader, ghost;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final shown = ghost ?? leader;
    return AnimatedScale(
      scale: over ? 1.14 : 1,
      duration: Motion.base,
      curve: Curves.easeOutBack,
      child: SizedBox.square(
        dimension: AssignRow.slot,
        child: CustomPaint(
          foregroundPainter: leader != null && ghost == null
              ? null
              : _Dashes(ghost != null ? c.good : c.inkFaint, whole: over),
          child: shown == null
              ? Icon(Icons.person_add_alt_1_outlined, color: c.inkFaint, size: 22)
              : AnimatedOpacity(
                  duration: Motion.quick,
                  opacity: ghost == null
                      ? 1
                      : over
                      ? .5
                      : .22,
                  child: Avatar(initials: shown.initials, role: shown.role, size: AssignRow.slot),
                ),
        ),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  _Dashes(this.color, {required this.whole});

  final Color color;
  final bool whole;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = color;
    final ring = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 1);
    if (whole) {
      canvas.drawOval(ring, pen);
      return;
    }
    const dashes = 14;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(ring, i * 2 * math.pi / dashes, math.pi / dashes, false, pen);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color || old.whole != whole;
}
