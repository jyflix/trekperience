import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'health_rounds.dart';
import 'today_parts.dart';

/// The round as a row of stones, one for each person. A cap is painted when
/// they are done, and the row moves along so that whoever is up stands in the
/// middle.
class RoundStrip extends StatefulWidget {
  const RoundStrip({required this.people, required this.at, required this.onPick, super.key});

  final List<Checkup> people;

  /// Whose turn it is. Past the last one it is nobody's.
  final int at;
  final ValueChanged<int> onPick;

  @override
  State<RoundStrip> createState() => _RoundStripState();
}

class _RoundStripState extends State<RoundStrip> {
  static const _step = 52.0;

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(jump: true));
  }

  @override
  void didUpdateWidget(RoundStrip old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _follow({bool jump = false}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final to = (20 + (widget.at + .5) * _step - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    jump || Motion.reduced(context)
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: Motion.settle, curve: Motion.cross);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 66,
    child: ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemExtent: _step,
      itemCount: widget.people.length,
      itemBuilder: (context, i) {
        final one = widget.people[i];
        final flagged = one.now?.needsAttention ?? false;
        final isUp = i == widget.at;
        final bare = one.now == null;
        return Pressable(
          onTap: () => widget.onPick(i),
          depth: .1,
          selected: isUp,
          label: [
            one.person.name,
            bare ? 'not checked yet' : 'checked',
            if (flagged) 'flagged',
          ].join(', '),
          child: Center(
            child: AnimatedScale(
              scale: isUp ? 1.16 : .86,
              duration: Motion.reduced(context) ? Duration.zero : Motion.base,
              curve: Motion.ascend,
              child: RoadStone(
                cap: flagged ? Palette.day.danger : Role.leader.cap,
                unpainted: bare,
                width: 40,
                planted: false,
                seed: i,
                onCap: bare
                    ? null
                    : Icon(flagged ? Icons.flag_rounded : Icons.check_rounded, color: Colors.white),
                child: Text(
                  initialsOf(one.person.name),
                  style: Type.label.copyWith(
                    color: bare && context.palette.night ? const Color(0xFFD5DEE3) : StonePaint.ink,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
