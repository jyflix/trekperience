import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Everyone who could lead a batch, by name.
final activeLeadersProvider = Provider<List<AppUser>>(
  (ref) => [
    for (final user in ref.watch(usersProvider))
      if (user.role == Role.leader && !user.suspended) user,
  ]..sort((a, b) => a.name.compareTo(b.name)),
);

/// What keeps a leader busy, soonest first: "Leads Brahmatal on 8–12 Jan."
/// Whoever else they walk for stays unnamed, and so does the trek.
String dutiesInWords(
  String leaderId, {
  required Iterable<Batch> among,
  required String? myId,
  required Trek? Function(String id) trekOf,
}) {
  final duties = [...among.where((batch) => batch.leaderId == leaderId && !batch.isOver)]
    ..sort((a, b) => a.start.compareTo(b.start));
  if (duties.isEmpty) return 'Nothing planned yet.';
  final mine = <String, List<String>>{};
  final elsewhere = <String>[];
  for (final batch in duties) {
    (batch.organiserId == myId
            ? mine.putIfAbsent(trekOf(batch.trekId)?.name ?? 'a batch of yours', () => [])
            : elsewhere)
        .add(Format.range(batch.start, batch.end));
  }
  return [
    if (mine.isNotEmpty)
      'Leads ${[for (final MapEntry(:key, :value) in mine.entries) '$key on ${_few(value)}'].join('; ')}.',
    if (elsewhere.isNotEmpty) 'Busy elsewhere on ${_few(elsewhere)}.',
  ].join(' ');
}

/// The first three of a list, and how many more there are.
String _few(List<String> dates) {
  final shown = dates.take(3).toList(), more = dates.length - shown.length;
  if (more > 0) return '${shown.join(', ')} and $more more';
  return shown.length == 1
      ? shown.single
      : '${shown.take(shown.length - 1).join(', ')} and ${shown.last}';
}

/// A leader's face with their first name, as it sits on the bench.
class LeaderFace extends StatelessWidget {
  const LeaderFace({
    required this.leader,
    this.picked = false,
    this.busy = false,
    this.away = false,
    this.note,
    this.size = 54,
    super.key,
  });

  final AppUser leader;
  final bool picked;

  /// Not free on the days in question.
  final bool busy;

  /// Lifted off the bench: only the place is left.
  final bool away;

  /// Stands under the name instead of "Free" or "Busy".
  final String? note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return SizedBox(
      width: size + 26,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: Motion.base,
            curve: Motion.ascend,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: picked ? c.ink : Colors.transparent, width: 2.5),
            ),
            child: Opacity(
              opacity: away
                  ? .16
                  : busy
                  ? .42
                  : 1,
              child: Avatar(initials: leader.initials, role: leader.role, size: size),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            leader.firstName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Type.smallStrong.copyWith(color: busy ? c.inkSoft : c.ink),
          ),
          Text(
            note ?? (busy ? 'Busy' : 'Free'),
            maxLines: 1,
            style: Type.caption.copyWith(color: busy || note != null ? c.inkSoft : c.good),
          ),
        ],
      ),
    );
  }
}

/// What to know about a leader before giving them a group.
class LeaderFacts extends ConsumerWidget {
  const LeaderFacts(this.leader, {this.brief = false, this.trailing, super.key});

  final AppUser leader;

  /// Courses by the letters every organiser knows them by, where room is short.
  final bool brief;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final duties = dutiesInWords(
      leader.id,
      among: ref.watch(batchesProvider),
      myId: ref.watch(currentUserProvider)?.id,
      trekOf: (id) => ref.watch(trekByIdProvider(id)),
    );
    final about = [
      if (leader.city.isNotEmpty) leader.city,
      if (leader.languages.isNotEmpty) 'Speaks ${leader.languages.join(', ')}',
    ].join('. ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(leader.name, style: Type.bodyStrong.ink(context)),
                  if (about.isNotEmpty) Text('$about.', style: Type.small.soft(context)),
                  const SizedBox(height: 3),
                  Text(duties, style: Type.small.soft(context)),
                ],
              ),
            ),
            if (leader.phone.isNotEmpty) ...[
              const SizedBox(width: 12),
              RoundAction(
                icon: Icons.call_outlined,
                label: 'Call ${leader.name}',
                onPressed: () => Outside.call(context, leader.phone),
              ),
            ],
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
        if (leader.certifications.isNotEmpty) ...[
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final paper in leader.certifications)
                Semantics(
                  label: paper,
                  excludeSemantics: true,
                  child: Tag(
                    brief ? _letters(paper) : paper,
                    icon: Icons.workspace_premium_outlined,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// "Basic Mountaineering Course (BMC)" as "BMC".
  static String _letters(String paper) =>
      RegExp(r'\(([^)]+)\)').firstMatch(paper)?.group(1) ?? paper;
}

/// The bench in a form: tap a face to choose, and read below why somebody
/// cannot come. Keeps its own page margin, so that faces can slide off the
/// edge of the screen.
class LeaderPicker extends ConsumerStatefulWidget {
  const LeaderPicker({
    required this.picked,
    required this.onPick,
    required this.clashOf,
    super.key,
  });

  /// Null leaves it open.
  final String? picked;
  final ValueChanged<String?> onPick;

  /// Why a leader cannot come on the chosen days, or null when they can.
  final String? Function(AppUser leader) clashOf;

  @override
  ConsumerState<LeaderPicker> createState() => _LeaderPickerState();
}

class _LeaderPickerState extends ConsumerState<LeaderPicker> {
  /// Tapped, and not free.
  String? _asked;

  @override
  Widget build(BuildContext context) {
    final leaders = [...ref.watch(activeLeadersProvider)];
    final clashes = {for (final leader in leaders) leader.id: ?widget.clashOf(leader)};
    leaders.sort((a, b) {
      final free = (clashes[a.id] == null ? 0 : 1) - (clashes[b.id] == null ? 0 : 1);
      return free != 0 ? free : a.name.compareTo(b.name);
    });
    final shown = leaders.where((leader) => leader.id == widget.picked).firstOrNull;
    final asked = leaders.where((leader) => leader.id == _asked).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            // Faces carry half of the margin themselves.
            padding: const EdgeInsets.symmetric(horizontal: Space.gutter - 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _later(context),
                for (final leader in leaders)
                  Pressable(
                    onTap: () {
                      final busy = clashes[leader.id] != null;
                      busy ? Haptics.tap() : Haptics.tick();
                      setState(() => _asked = busy ? leader.id : null);
                      if (!busy) widget.onPick(leader.id);
                    },
                    depth: .06,
                    selected: leader.id == widget.picked,
                    label: '${leader.name}, ${clashes[leader.id] ?? 'free'}',
                    child: LeaderFace(
                      leader: leader,
                      picked: leader.id == widget.picked,
                      busy: clashes[leader.id] != null,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: Space.page,
          child: AnimatedSize(
            duration: Motion.reduced(context) ? Duration.zero : Motion.base,
            curve: Motion.ascend,
            alignment: Alignment.topLeft,
            child: asked != null
                ? Text(
                    clashes[asked.id] ?? '${asked.firstName} is free.',
                    style: Type.small.tint(context.palette.warn),
                  )
                : shown != null
                ? LeaderFacts(shown, key: ValueKey(shown.id))
                : Text(
                    'Members will read that the leader is still to be named.',
                    style: Type.small.soft(context),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _later(BuildContext context) {
    final c = context.palette;
    final picked = widget.picked == null;
    return Pressable(
      onTap: () {
        Haptics.tick();
        setState(() => _asked = null);
        widget.onPick(null);
      },
      depth: .06,
      selected: picked,
      label: 'Decide later',
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            Container(
              width: 65,
              height: 65,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: picked ? c.ink : Colors.transparent, width: 2.5),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.sunken, shape: BoxShape.circle),
                child: Icon(Icons.more_horiz_rounded, color: c.inkSoft),
              ),
            ),
            const SizedBox(height: 4),
            Text('Later', style: Type.smallStrong.ink(context)),
          ],
        ),
      ),
    );
  }
}
