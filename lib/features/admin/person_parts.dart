import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/seed/people.dart' show isSampleNumber;
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'person_record.dart';

/// Who somebody is, from what they said about themselves.
class PersonFacts extends StatelessWidget {
  const PersonFacts(this.user, this.record, {super.key});

  final AppUser user;
  final PersonRecord record;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (user.bio.isNotEmpty) ...[
          Text(
            '“${user.bio}”',
            style: Type.body.copyWith(color: context.palette.ink, height: 1.45),
          ),
          const SizedBox(height: 16),
        ],
        RowGroup(
          children: [
            if (user.phone.isEmpty)
              const TrailRow(
                icon: Icons.phone_disabled_outlined,
                title: 'No phone number',
                detail: 'They have not given one yet',
              )
            else
              TrailRow(
                icon: Icons.call_outlined,
                title: user.phone,
                detail: isSampleNumber(user.phone)
                    ? 'Sample person: this number cannot ring'
                    : 'Call ${user.firstName}',
                onTap: () => Outside.call(context, user.phone),
              ),
            if (user.company case final name?)
              TrailRow(icon: Icons.storefront_outlined, title: name, detail: 'Their company'),
            if (user.certifications.isNotEmpty)
              TrailRow(
                icon: Icons.workspace_premium_outlined,
                title: Format.plural(user.certifications.length, 'certificate'),
                detail: user.certifications.join('\n'),
              ),
            if (user.languages.isNotEmpty)
              TrailRow(
                icon: Icons.translate_rounded,
                title: 'Speaks',
                detail: user.languages.join(', '),
              ),
            TrailRow(
              icon: Icons.badge_outlined,
              title: user.idProof == null ? 'No ID yet' : 'ID: ${user.idProof}',
              detail: user.idProof == null
                  ? 'They need one to become a member'
                  : 'Only the kind is kept, not the number',
            ),
          ],
        ),
      ],
    );
  }
}

/// How much somebody has done here, in a few numbers. Only what there is:
/// a row of zeros says nothing about an organiser.
class PersonFigures extends StatelessWidget {
  const PersonFigures(this.record, {super.key});

  final PersonRecord record;

  @override
  Widget build(BuildContext context) {
    final figures = [
      for (final (count, one, many) in [
        (record.walked.length, 'trek walked', 'treks walked'),
        (record.led.length, 'batch led', 'batches led'),
        (record.listed.length, 'trek listed', 'treks listed'),
        (record.selling.length, 'batch to come', 'batches to come'),
        (record.posts, 'post', 'posts'),
        (record.takenDown, 'taken down', 'taken down'),
        (record.incidents, 'incident raised', 'incidents raised'),
      ])
        if (count > 0) Figure(value: '$count', label: count == 1 ? one : many, size: 30),
    ];
    return figures.isEmpty
        ? Text(
            'Has not walked, written or raised anything here yet.',
            style: Type.body.soft(context),
          )
        : Wrap(spacing: 30, runSpacing: 16, children: figures);
  }
}

/// Trips and batches still to come. The one they are out with has a band of its
/// own.
class PersonAhead extends ConsumerWidget {
  const PersonAhead(this.record, {super.key});

  final PersonRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RowGroup(
    children: [
      for (final batch in record.leadingLater)
        TrailRow(
          icon: Icons.flag_outlined,
          title:
              'Leads ${ref.watch(trekByIdProvider(batch.trekId))?.name ?? 'a trek that is gone'}',
          detail: Format.range(batch.start, batch.end),
          onTap: () => context.push(Routes.trek(batch.trekId)),
        ),
      for (final trip in record.booked)
        TrailRow(
          icon: Icons.confirmation_number_outlined,
          title: trip.trek.name,
          detail:
              '${Format.range(trip.batch.start, trip.batch.end)}, '
              '${Format.plural(trip.booking.heads, 'seat')}',
          onTap: () => context.push(Routes.trek(trip.trek.id)),
        ),
    ],
  );
}

/// What they did and when, the newest first. Shows a handful until asked.
class DeedList extends StatefulWidget {
  const DeedList(this.deeds, {super.key});

  final List<Deed> deeds;

  @override
  State<DeedList> createState() => _DeedListState();
}

class _DeedListState extends State<DeedList> {
  static const _few = 6;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final deeds = widget.deeds;
    final shown = _all || deeds.length <= _few + 2 ? deeds : deeds.take(_few).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final deed in shown) _DeedRow(deed),
        if (shown.length < deeds.length)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: QuietButton(
              label: 'Show all ${deeds.length}',
              onPressed: () => setState(() => _all = true),
            ),
          ),
      ],
    );
  }
}

class _DeedRow extends StatelessWidget {
  const _DeedRow(this.deed);

  final Deed deed;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(deed.icon, size: 20, color: c.inkSoft),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(deed.text, style: Type.small.copyWith(color: c.ink, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text(Format.date(deed.at), style: Type.small.soft(context)),
                ],
              ),
            ),
            if (deed.route != null) Icon(Icons.chevron_right_rounded, size: 20, color: c.inkFaint),
          ],
        ),
      ),
    );
    return deed.route == null
        ? row
        : Pressable(onTap: () => context.push(deed.route!), depth: .015, child: row);
  }
}
