import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import 'calibrate_sheet.dart';
import 'compass_maths.dart';

/// The heading, and under it its name or, with a direction locked, how far off
/// they are.
class CompassFigures extends StatelessWidget {
  const CompassFigures({
    required this.degrees,
    required this.bearing,
    required this.isOn,
    required this.ink,
    required this.size,
    super.key,
  });

  final ValueNotifier<int?> degrees;
  final double? bearing;
  final bool isOn;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: degrees,
    builder: (context, degrees, _) {
      if (degrees == null) {
        return Padding(
          padding: const EdgeInsets.only(top: 30),
          child: Text('Finding north', textAlign: TextAlign.center, style: Type.title.tint(ink)),
        );
      }
      final place = Bearing.of(degrees.toDouble());
      final off = bearing == null ? null : turnTo(degrees.toDouble(), bearing!).round();
      final words = off == null
          ? place.label
          : isOn
          ? 'On course'
          : off > 0
          ? '${off.abs()}° to the right'
          : '${off.abs()}° to the left';
      return Semantics(
        label: 'Heading $degrees degrees, $words',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                '$degrees°',
                textScaler: TextScaler.noScaling,
                style: Type.figure(size, weight: 700).tint(ink),
              ),
              Row(
                children: [
                  if (off != null && !isOn && off < 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Icon(Icons.turn_left_rounded, size: 24, color: ink),
                    ),
                  Text(
                    words,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                    style: Type.title.tint(ink),
                  ),
                  if (off != null && !isOn && off > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: Icon(Icons.turn_right_rounded, size: 24, color: ink),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// What the compass can be trusted with, and the button that keeps a direction.
class CompassFoot extends StatelessWidget {
  const CompassFoot({
    required this.isMissing,
    required this.isDisturbed,
    required this.isSettled,
    required this.bearing,
    required this.sunOf,
    required this.canAskSun,
    required this.onAskSun,
    required this.onLock,
    required this.onRelease,
    required this.onRetry,
    required this.ready,
    super.key,
  });

  final bool isMissing, isDisturbed, isSettled, canAskSun;
  final double? bearing;

  /// The place the sun is worked out for, when it is not where they stand.
  final String? sunOf;
  final VoidCallback onAskSun, onLock, onRelease, onRetry;
  final ValueNotifier<int?> ready;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final locked = bearing;
    final words = isMissing
        ? canAskSun
              ? 'This phone has none, or it is asleep. The sun can stand in for it, once the app '
                    'knows where you are.'
              : 'When the sun rises or sets, turn the phone until the sun on the ring is in line '
                    'with the real one. N then points north.'
        : !isSettled
        ? 'This phone has to get to know its own magnets. Draw an eight in the air with it until '
              'a heading appears.'
        : isDisturbed
        ? 'Something magnetic is close. Do not trust this until it is gone.'
        : locked != null
        ? 'Locked on ${wholeDegrees(locked)}°. The way back is ${wholeDegrees(locked + 180)}°.'
        : 'Magnetic north. The skyline is a drawing'
              '${sunOf == null ? '.' : ', the sun is that of $sunOf.'}';
    return ColoredBox(
      color: c.ground,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, 14),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.35,
              child: Row(
                children: [
                  if (isMissing || isDisturbed || !isSettled) ...[
                    Icon(Icons.error_outline_rounded, size: 24, color: c.warn),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Semantics(
                      liveRegion: isMissing || isDisturbed || !isSettled,
                      child: Text(
                        words,
                        style: isMissing || isDisturbed || !isSettled
                            ? Type.smallStrong.ink(context)
                            : Type.small.soft(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (canAskSun)
                    RoundAction(
                      icon: Icons.wb_twilight_rounded,
                      label: 'Show where the sun rises and sets here',
                      onPressed: onAskSun,
                    )
                  else if (!isMissing)
                    RoundAction(
                      icon: Icons.all_inclusive_rounded,
                      label: 'Calibrate',
                      onPressed: () => showCalibration(context),
                    ),
                ],
              ),
            ),
          ),
          BottomDock(
            // Both buttons stand equally high, so the horizon keeps still.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: isMissing
                  ? QuietButton(
                      label: 'Ask the compass again',
                      icon: Icons.refresh_rounded,
                      expand: true,
                      onPressed: onRetry,
                    )
                  : ValueListenableBuilder(
                      valueListenable: ready,
                      builder: (_, degrees, _) => locked != null
                          ? QuietButton(
                              label: 'Let go of ${wholeDegrees(locked)}°',
                              expand: true,
                              onPressed: onRelease,
                            )
                          : SunButton(
                              label: 'Keep this direction',
                              icon: Icons.flag_rounded,
                              onPressed: degrees == null ? null : onLock,
                            ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
