import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/live/position_source.dart';

/// What is wrong with the GPS and what to do about it. Never shown as a
/// failure of the walk: there is always a way on.
class GpsNote extends ConsumerWidget {
  const GpsNote({required this.trouble, this.onRetry, this.onSimulate, super.key});

  final GpsTrouble trouble;

  /// Null when it solves itself, as poor reception does.
  final VoidCallback? onRetry;

  /// Offers the simulated walk instead. Null once a real one is on.
  final VoidCallback? onSimulate;

  static (String, String, IconData) words(GpsTrouble trouble) => switch (trouble) {
    GpsTrouble.off => (
      'Location is switched off',
      'Switch it on in the phone’s settings, then try again. GPS needs no network.',
      Icons.location_off_rounded,
    ),
    GpsTrouble.denied => (
      'The app may not see where you are',
      'Try again and allow it while you use the app. Your walk is recorded on this phone only.',
      Icons.location_disabled_rounded,
    ),
    GpsTrouble.blocked => (
      'Location is blocked for this app',
      'The phone will not ask you again. Open the app’s settings and allow location there.',
      Icons.lock_outline_rounded,
    ),
    GpsTrouble.rough => (
      'The phone only gives a rough position',
      'Good to a kilometre or two, too little to draw a walk. Switch on the precise location for '
          'this app in the phone’s settings, then try again.',
      Icons.blur_on_rounded,
    ),
    GpsTrouble.weak => (
      'The GPS cannot see enough sky',
      'Step out from under rock or thick trees for a minute. Your time still counts, the distance '
          'waits.',
      Icons.satellite_alt_rounded,
    ),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final (title, what, icon) = words(trouble);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Panel(
        color: c.warnWash,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 24, color: c.warn),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: Type.heading.ink(context))),
              ],
            ),
            const SizedBox(height: 6),
            Text(what, style: Type.body.ink(context)),
            if (trouble != GpsTrouble.weak || onSimulate != null) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (trouble case GpsTrouble.off || GpsTrouble.blocked || GpsTrouble.rough)
                    QuietButton(
                      label: 'Open settings',
                      onPressed: () => ref.read(positionSourceProvider).openSettings(trouble),
                    ),
                  if (onRetry case final retry?) QuietButton(label: 'Try again', onPressed: retry),
                  if (onSimulate case final simulate?)
                    QuietButton(label: 'Walk it here instead', onPressed: simulate),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
