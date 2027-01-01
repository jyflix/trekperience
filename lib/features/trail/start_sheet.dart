import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/access_note.dart';
import '../../common/heights.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'trail_plan.dart';

/// Asks where on the route the walk begins, in km from the trailhead. Null
/// when they change their mind.
///
/// The distance walked says where somebody is, so a walk that begins at the
/// second camp has to know it. On a day trek there is nothing to ask, unless
/// the trek was closed or restricted when it was last checked.
Future<double?> askStart(BuildContext context, TrailOffer offer) async {
  final trek = offer.trek;
  if (trek.isClosed) {
    final open = await showTrailSheet<bool>(
      context,
      title: '${trek.name} was closed on ${checkedDay(trek)}',
      builder: (_) => _MayIGo(trek, yes: 'I asked, it is open now'),
    );
    if (open != true || !context.mounted) return null;
  } else if (offer.needsLeave) {
    final may = await showTrailSheet<bool>(
      context,
      title: '${trek.name} is restricted',
      builder: (_) => _MayIGo(trek, yes: 'I asked, I may go'),
    );
    if (may != true || !context.mounted) return null;
  }
  if (trek.days == 1) return 0;
  return showTrailSheet<double>(
    context,
    title: 'Where are you starting?',
    builder: (_) => _Starts(offer),
  );
}

/// What the trek's own note says, all of it, before they set out.
class _MayIGo extends StatelessWidget {
  const _MayIGo(this.trek, {required this.yes});

  final Trek trek;

  /// What somebody says who has asked.
  final String yes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HeightText(trek.accessNote, style: Type.body.ink(context)),
      const SizedBox(height: 12),
      Text(
        'As of ${checkedDay(trek)}. This app cannot know whether that has changed. Ask the people '
        'in charge there before you set out.',
        style: Type.body.soft(context),
      ),
      const SizedBox(height: 20),
      SunButton(label: yes, onPressed: () => Navigator.of(context).pop(true)),
      const SizedBox(height: 10),
      QuietButton(
        label: 'Not now',
        expand: true,
        onPressed: () => Navigator.of(context).pop(false),
      ),
    ],
  );
}

class _Starts extends ConsumerWidget {
  const _Starts(this.offer);

  final TrailOffer offer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = offer.trek;
    final planned = trek.waypoints.reduce(
      (a, b) => (a.km - offer.startKm).abs() <= (b.km - offer.startKm).abs() ? a : b,
    );
    // The last place is where the route ends, so nobody starts there.
    final others = [
      for (final place in trek.waypoints)
        if (place != planned && place != trek.waypoints.last) place,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunButton(
          label: '${placeName(planned)}, ${ref.altitude(planned.altitudeM)}',
          onPressed: () => Navigator.of(context).pop(planned.km),
        ),
        const SizedBox(height: 8),
        for (final place in others) ...[
          TrailRow(
            title: place.name,
            detail: '${ref.altitude(place.altitudeM)}, ${Format.km(place.km)} along',
            onTap: () => Navigator.of(context).pop(place.km),
          ),
          if (place != others.last) Divider(height: 1, color: context.palette.line),
        ],
      ],
    );
  }
}
