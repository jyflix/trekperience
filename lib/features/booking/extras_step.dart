import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/gear_for.dart';
import '../../data/store/prepare.dart';
import '../../domain/domain.dart';
import 'booking_draft.dart';
import 'fare_lines.dart';
import 'step_frame.dart';
import 'trip_words.dart';

/// Third stop: what to have carried, driven or lent. Everything here is for
/// everyone on the booking, because that is how the fare works.
class ExtrasStep extends ConsumerWidget {
  const ExtrasStep({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(draftBatchProvider(trek.id));
    if (batch == null) return const SizedBox();
    final people = ref.watch(draftPeopleProvider(trek.id));
    final heads = people.length, goes = people.any((person) => person.isSelf);
    final extras = ref.watch(bookingDraftProvider(trek.id).select((draft) => draft.extras));
    final packed = ref.watch(packingProvider(trek.id)).packed;
    final leftOut = ref.watch(bookingDraftProvider(trek.id).select((draft) => draft.leftOut));
    final month = Format.month(batch.start.month);
    final gear = rentableFor(trek, batch.start.month, days: batch.days);
    void set(Extras next) {
      Haptics.tap();
      ref.read(bookingDraftProvider(trek.id).notifier).setExtras(next);
    }

    final all = heads > 1
        ? 'For $heads people'
        : goes || people.isEmpty
        ? 'For you'
        : 'For ${firstName(people.single.name)}';
    final span = Format.days(batch.days);
    return StepFrame(
      title: 'Anything to make it easier?',
      children: [
        Text(
          heads > 1
              ? 'All of this is optional. What you pick is for ${heads == 2 ? 'both' : 'all $heads'} of ${goes ? 'you' : 'them'}.'
              : 'All of this is optional.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 18),
        _Group(
          children: [
            if (trek.days > 1)
              _ExtraRow(
                title: 'Rucksack offloading',
                detail: 'A mule or porter takes the big bags. You walk with a daypack.',
                price: Fare.offloadPerDayInr * batch.days * heads,
                note: '$all, $span',
                picked: extras.offloading,
                onTap: () => set(extras.copyWith(offloading: !extras.offloading)),
              ),
            _ExtraRow(
              title: 'Shared transport',
              detail:
                  'A seat in the group’s vehicle '
                  '${trek.driveFrom == null ? '' : 'from ${trek.driveFrom} '}'
                  'to ${shortPlaceName(trek.base.name)} and back.',
              price: Fare.transportInr * heads,
              note: '$all, both ways',
              picked: extras.transport,
              onTap: () => set(extras.copyWith(transport: !extras.transport)),
            ),
          ],
        ),
        if (gear.isNotEmpty) ...[
          SectionTitle('Rent gear for $month'),
          _Group(
            children: [
              for (final item in gear)
                _ExtraRow(
                  title: gearShortName(item),
                  detail: packed.contains(item.id)
                      ? 'You have ticked this off on your packing list.'
                      : _lentWords[item.id] ?? item.why,
                  tag: item.essential ? 'Essential' : null,
                  price: item.rentPerDayInr! * batch.days * heads,
                  note: '${Format.inr(item.rentPerDayInr!)} a day each',
                  picked: extras.gearIds.contains(item.id),
                  onTap: () => set(
                    extras.copyWith(
                      gearIds: {
                        for (final id in extras.gearIds)
                          if (id != item.id) id,
                        if (!extras.gearIds.contains(item.id)) item.id,
                      },
                    ),
                  ),
                ),
            ],
          ),
          if (noBagFor(trek, batch.start.month, days: batch.days) case final colder?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(colder, style: Type.small.ink(context)),
            ),
          if (extras.gearIds.any(_sized.contains))
            const _Note('Once you have booked, tell the organiser your size in the batch room.'),
        ],
        if (leftOut.isNotEmpty)
          _Note(
            'Not lent out for $month, so off the bill: '
            '${[for (final item in gearCatalog)
              if (leftOut.contains(item.id)) gearShortName(item)].join(', ')}.',
          ),
      ],
    );
  }
}

/// What to say about gear that is somebody else's, where the packing list only
/// speaks of one's own.
const _lentWords = {'boots': 'If you have a pair you have walked in, take those instead.'};

/// Lent gear that has to fit somebody.
const _sized = {'boots', 'padded-jacket', 'rain-jacket', 'over-trousers'};

class _Note extends StatelessWidget {
  const _Note(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(words, style: Type.small.ink(context)),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ClipRRect(
      borderRadius: Corners.cardAll,
      child: ColoredBox(
        color: c.surface,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, indent: 18, endIndent: 18, color: c.line),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

class _ExtraRow extends StatelessWidget {
  const _ExtraRow({
    required this.title,
    required this.detail,
    required this.price,
    required this.note,
    required this.picked,
    required this.onTap,
    this.tag,
  });

  final String title;
  final String detail;

  /// For everyone and the whole trek, as it will be on the bill.
  final int price;
  final String note;
  final bool picked;
  final VoidCallback onTap;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .012,
      selected: picked,
      child: AnimatedContainer(
        duration: Motion.base,
        color: picked ? c.sunWash : c.surface,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: TickBox(picked: picked),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(title, style: Type.label.ink(context)),
                      Text(
                        Format.inr(price),
                        style: Type.figure(17, weight: 620, width: 84).ink(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(detail, style: Type.small.soft(context)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 9,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (tag case final tag?) Tag(tag, tone: Tone.info),
                      Text(note, style: Type.small.soft(context)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A square that gets a tick, for things of which someone can pick several.
class TickBox extends StatelessWidget {
  const TickBox({required this.picked, super.key});

  final bool picked;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return AnimatedContainer(
      duration: Motion.base,
      curve: Motion.ascend,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        color: picked ? c.ink : c.ink.withValues(alpha: 0),
        border: Border.all(color: picked ? c.ink : c.inkFaint, width: 1.8),
      ),
      child: AnimatedScale(
        duration: Motion.base,
        curve: Motion.ascend,
        scale: picked ? 1 : 0,
        child: Icon(Icons.check_rounded, size: 17, color: c.surface),
      ),
    );
  }
}
