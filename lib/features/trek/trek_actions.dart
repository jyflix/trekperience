import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/open_route.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// Sends the key facts to a friend as plain text.
class ShareAction extends ConsumerWidget {
  const ShareAction({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    return Builder(
      builder: (context) => RoundAction(
        icon: Icons.ios_share_rounded,
        label: 'Share',
        onScene: true,
        onPressed: () => Outside.share(context, trekInWords(trek, feet: feet), subject: trek.name),
      ),
    );
  }
}

/// What a friend needs to know to say yes, with the state of the trail before
/// the price.
String trekInWords(Trek trek, {required bool feet}) {
  final km = Format.km(trek.distanceKm);
  final on = DateTime.tryParse(trek.checkedOn);
  final checked = on == null ? '' : ' (checked on ${Format.date(on)})';
  final lead = splitNote(trek.accessNote).lead, note = feet ? heightsInFeet(lead) : lead;
  return [
    '${trek.name} (${trek.devanagari})',
    [if (trek.district.isNotEmpty) trek.district, trek.state].join(', '),
    '',
    '${trek.difficulty.label}. ${Format.days(trek.days)}, $km on foot.',
    'Highest point: ${trek.high.name}, ${Format.altitude(trek.high.altitudeM, feet: feet)}.',
    'Best in ${Format.monthList(trek.bestMonths)}.',
    '',
    '${trek.access.label}$checked. $note'.trim(),
    if (!trek.isClosed) 'From ${Format.inr(trek.priceFromInr)} a person.',
    '',
    'Shared from Trekperience',
  ].join('\n');
}

/// Puts the trek in the pair to compare, and offers the comparison as soon as
/// there are two.
class CompareAction extends ConsumerWidget {
  const CompareAction({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(settingsProvider.select((s) => s.compareIds.contains(trek.id)));
    return RoundAction(
      icon: Icons.compare_rounded,
      label: picked ? 'Picked to compare. Tap to remove' : 'Compare with another trek',
      active: picked,
      onScene: true,
      onPressed: () {
        ref.read(settingsProvider.notifier).toggleCompare(trek.id);
        final pair = ref.read(settingsProvider).compareIds;
        if (!pair.contains(trek.id)) {
          showToast(context, '${trek.name} is out of the comparison.');
          return;
        }
        final above = aboveThePages(context);
        final other = [
          for (final id in pair)
            if (id != trek.id) ref.read(trekByIdProvider(id)),
        ].nonNulls.firstOrNull;
        if (other == null) {
          showToast(
            context,
            'Pick one more trek to compare with ${trek.name}.',
            icon: Icons.compare_rounded,
            action: 'Explore',
            onAction: () => openRoute(above, Routes.explore),
          );
        } else {
          showToast(
            context,
            '${other.name} and ${trek.name}',
            icon: Icons.compare_rounded,
            action: 'Compare',
            onAction: () => above.push(Routes.compare(other.id, trek.id)),
          );
        }
      },
    );
  }
}
