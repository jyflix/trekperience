import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'leader_bench.dart';
import 'text_action.dart';

/// The bench at the foot of the screen, with a few words above it about
/// whatever is picked.
class AssignDock extends StatelessWidget {
  const AssignDock({
    required this.leaders,
    required this.ahead,
    required this.faces,
    required this.picked,
    required this.chosen,
    required this.clashes,
    required this.asked,
    required this.held,
    required this.onPick,
    required this.onDrop,
    required this.onTakeOff,
    required this.onLift,
    required this.onMove,
    required this.onLetGo,
    required this.onTakenAway,
    super.key,
  });

  final List<AppUser> leaders;

  /// How many batches each leader has ahead, for any organiser.
  final Map<String, int> ahead;
  final Map<String, GlobalKey> faces;

  /// The leader waiting for a batch.
  final AppUser? picked;

  /// The batch waiting for a leader.
  final Departure? chosen;

  /// Why each of the busy ones cannot take the [chosen] batch.
  final Map<String, String> clashes;

  /// The busy one who was tapped.
  final AppUser? asked;

  /// Whose place on the bench is empty.
  final String? held;
  final ValueChanged<AppUser> onPick;

  /// Forgets what was picked.
  final VoidCallback onDrop;
  final VoidCallback onTakeOff;
  final void Function(AppUser leader, Offset at) onLift;
  final ValueChanged<Offset> onMove;
  final ValueChanged<Offset> onLetGo;

  /// The phone took the finger away, for a call or for another page. Nobody has
  /// let go of the leader then.
  final VoidCallback onTakenAway;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              // Long papers and large letters scroll; the batches stay in view.
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .3),
              child: Grow(
                child: SingleChildScrollView(
                  padding: Space.pageOf(context).copyWith(top: 14),
                  child: _words(context),
                ),
              ),
            ),
            const SizedBox(height: 10),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: Space.sideOf(context) - 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final leader in leaders) _seat(leader)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seat(AppUser leader) {
    final busy = clashes[leader.id];
    final n = ahead[leader.id] ?? 0;
    return Listener(
      onPointerCancel: (_) => onTakenAway(),
      child: GestureDetector(
        onVerticalDragStart: (drag) => onLift(leader, drag.globalPosition),
        onVerticalDragUpdate: (drag) => onMove(drag.globalPosition),
        onVerticalDragEnd: (drag) => onLetGo(drag.velocity.pixelsPerSecond),
        child: Pressable(
          onTap: () => onPick(leader),
          depth: .06,
          selected: picked?.id == leader.id,
          label: [
            leader.name,
            if (chosen != null)
              busy ?? 'free then'
            else
              '${Format.plural(n, 'batch', 'batches')} ahead',
          ].join(', '),
          child: LeaderFace(
            key: faces[leader.id],
            leader: leader,
            picked: picked?.id == leader.id,
            busy: busy != null,
            away: held == leader.id,
            note: chosen != null
                ? null
                : n == 0
                ? 'None yet'
                : Format.plural(n, 'batch', 'batches'),
          ),
        ),
      ),
    );
  }

  Widget _words(BuildContext context) {
    if (leaders.isEmpty) {
      return Text(
        'There are no active leaders yet. An admin approves the ones who apply.',
        style: Type.small.soft(context),
      );
    }
    if (picked case final leader?) {
      return LeaderFacts(
        leader,
        key: ValueKey(leader.id),
        brief: true,
        trailing: RoundAction(
          icon: Icons.close_rounded,
          label: 'Pick someone else',
          onPressed: onDrop,
        ),
      );
    }
    if (chosen case final d?) {
      final busy = asked == null ? null : clashes[asked!.id];
      final free = leaders.length - clashes.length;
      return Row(
        key: ValueKey(d.batch.id),
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${d.trek.name}, ${d.dates}', style: Type.smallStrong.ink(context)),
                const SizedBox(height: 1),
                Text(
                  busy ??
                      (free == 0
                          ? 'Nobody is free on these days.'
                          : '${Format.plural(free, 'leader is', 'leaders are')} free. '
                                'Tap one.'),
                  style: busy == null
                      ? Type.small.soft(context)
                      : Type.small.tint(context.palette.warn),
                ),
              ],
            ),
          ),
          if (d.leader != null)
            TextAction(label: 'Take ${d.leader!.firstName} off', onTap: onTakeOff),
        ],
      );
    }
    return Text('Drag a leader up to a batch, or tap both.', style: Type.small.soft(context));
  }
}
