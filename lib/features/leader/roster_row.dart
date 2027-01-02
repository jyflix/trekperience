import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/roster.dart';
import '../../domain/domain.dart';
import 'health_rounds.dart';

/// Somebody on the roster. The stone on the left is the tick: bare until they
/// are here, then its cap is painted in the leader's green.
class RosterRow extends StatefulWidget {
  const RosterRow({
    required this.entry,
    required this.now,
    required this.onOpen,
    required this.onTick,
    required this.showsHealth,
    this.leaving = false,
    this.onFold,
    this.onGone,
    super.key,
  });

  final RosterEntry entry;
  final DateTime now;
  final VoidCallback onOpen;

  /// Null when nobody can be checked in, before the first day and after the last.
  final VoidCallback? onTick;
  final bool showsHealth;

  /// Lets the paint dry, folds the row away, and then calls [onGone]. What is
  /// below begins to move up with [onFold].
  final bool leaving;
  final VoidCallback? onFold, onGone;

  @override
  State<RosterRow> createState() => _RosterRowState();
}

class _RosterRowState extends State<RosterRow> with SingleTickerProviderStateMixin {
  late final AnimationController _leave =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))
        ..addListener(() {
          final folds = _leave.value >= .8;
          if (folds && !_folds) widget.onFold?.call();
          _folds = folds;
        })
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) widget.onGone?.call();
        });
  bool _folds = false;
  late final _fold = CurvedAnimation(
    parent: ReverseAnimation(_leave),
    curve: const Interval(0, .2, curve: Motion.cross),
  );

  @override
  void didUpdateWidget(RosterRow old) {
    super.didUpdateWidget(old);
    if (old.leaving == widget.leaving) return;
    widget.leaving ? _leave.forward(from: 0) : _leave.value = 0;
  }

  @override
  void dispose() {
    _fold.dispose();
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final entry = widget.entry, person = entry.participant, here = entry.checkedIn;
    final latest = widget.showsHealth ? entry.latest : null;
    final flagged = latest?.needsAttention ?? false;
    final about = [
      '${person.age}',
      if (widget.showsHealth) ?person.bloodGroup,
      entry.booking.code,
      if (entry.booking.extras.offloading) 'offloading',
    ].join(', ');
    return SizeTransition(
      sizeFactor: _fold,
      alignment: Alignment.topCenter,
      child: Row(
        children: [
          Pressable(
            onTap: widget.onTick,
            depth: .08,
            selected: here,
            label: here
                ? '${person.name} is here${widget.onTick == null ? '' : '. Undo'}'
                : '${person.name} is not here${widget.onTick == null ? '' : ' yet. Check in'}',
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 9, 16, 9),
              child: RoadStone(
                cap: Role.leader.cap,
                unpainted: !here,
                width: 48,
                planted: false,
                seed: person.name.length,
                onCap: here ? Icon(Icons.check_rounded, color: Role.leader.onCap, size: 24) : null,
                child: Text(
                  person.name.isEmpty ? '?' : person.name[0],
                  style: Type.title.copyWith(
                    color: here || !c.night ? StonePaint.ink : const Color(0xFFD5DEE3),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Pressable(
              onTap: widget.onOpen,
              depth: .012,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 80),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(person.name, style: Type.heading.ink(context)),
                            const SizedBox(height: 3),
                            Text(about, style: Type.small.soft(context)),
                            if (flagged) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.flag_rounded, size: 17, color: c.danger),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      '${flagLine(latest!)}, '
                                      '${Format.ago(latest.at, widget.now)}',
                                      style: Type.smallStrong.copyWith(color: c.danger),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
