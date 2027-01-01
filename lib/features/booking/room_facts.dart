import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../common/person.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/seed/people.dart';
import '../../data/store/bookings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'trip_words.dart';

/// Where and when to be there, and whom to ring: what people open the room for
/// on the morning itself.
class RoomFacts extends ConsumerWidget {
  const RoomFacts({required this.batch, required this.trek, super.key});

  final Batch batch;
  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final leader = ref.watch(userByIdProvider(batch.leaderId ?? ''));
    final organiser = ref.watch(userByIdProvider(batch.organiserId));
    final heads = Format.plural(ref.watch(headsProvider(batch.id)), 'person', 'people');
    final person = leader ?? organiser;
    final tiles = [
      _Tile(
        leading: Icon(Icons.place_outlined, size: 23, color: context.palette.inkSoft),
        title: '${Format.day(batch.start)}, ${batch.reportTime}',
        detail: batch.meetingPoint,
        label:
            'Report on ${Format.day(batch.start)}, ${batch.reportTime}, at ${batch.meetingPoint}. '
            'Opens ${shortPlaceName(trek.base.name)} in your maps app.',
        onTap: () => Outside.map(context, trek.base.lat, trek.base.lng, trek.base.name),
      ),
      if (leader != null && leader.id == me?.id)
        _Tile(
          leading: PersonAvatar(leader.id, size: 36),
          title: 'You lead $heads',
          detail: 'Open your roster',
          onTap: () => context.go(Routes.roster),
        )
      else if (person != null && person.id != me?.id)
        _Tile(
          leading: PersonAvatar(person.id, size: 36),
          title: leader == null ? person.company ?? person.name : '${person.firstName} leads',
          detail: isSampleNumber(person.phone) ? 'Call, demo number' : 'Call ${person.phone}',
          label: [
            'Call ${person.name}, ${leader == null ? 'organiser' : 'your leader'}',
            if (isSampleNumber(person.phone)) 'a demo number that does not ring',
          ].join(', '),
          onTap: () => Outside.call(context, person.phone),
        )
      else
        _Tile(
          leading: Icon(Icons.groups_outlined, size: 23, color: context.palette.inkSoft),
          title: heads,
          detail: 'No leader yet',
          onTap: () => context.push(Routes.assign),
        ),
    ];
    final narrow =
        MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 340;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.gutter - 8, 0, Space.gutter - 8, 8),
      child: narrow
          ? Column(children: tiles)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: tiles.first),
                Expanded(flex: 10, child: tiles.last),
              ],
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.leading,
    required this.title,
    required this.detail,
    required this.onTap,
    this.label,
  });

  final Widget leading;
  final String title;
  final String detail;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: label ?? '$title. $detail',
    focusRadius: Corners.controlAll,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          children: [
            SizedBox(width: 36, child: Center(child: leading)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Type.smallStrong.ink(context),
                  ),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Type.small.soft(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
