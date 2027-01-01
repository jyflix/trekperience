import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/account_switcher.dart';
import '../../common/reminder_row.dart';
import '../../common/role_scene.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/session.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../data/store/world.dart';
import 'settings_reset.dart';
import 'settings_sky.dart';

/// How the app looks, feels and counts on this phone, and the switches of the
/// demo itself.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: CustomScrollView(
      slivers: [
        SettingsSky(scene: ref.watch(roleProvider).scene, night: context.palette.night),
        SliverPadding(
          padding: Space.page.copyWith(top: 10, bottom: MediaQuery.paddingOf(context).bottom + 32),
          sliver: SliverList.list(
            children: Ascend.all(const [
              _Appearance(),
              _Heights(),
              _Feel(),
              _Phone(),
              _Account(),
              _Demo(),
            ]),
          ),
        ),
      ],
    ),
  );
}

class _Appearance extends ConsumerWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Segments(
          options: const {'light': 'Day', 'dark': 'Night', 'system': 'Phone'},
          value: mode,
          onChanged: (mode) =>
              ref.read(settingsProvider.notifier).change((s) => s.copyWith(themeMode: mode)),
        ),
        const SizedBox(height: 10),
        Text(switch (mode) {
          'light' => 'Always light. Easiest to read in the sun and on snow.',
          'dark' => 'Always dark. Kind to your eyes, and to others in the tent.',
          _ => 'Light or dark, whichever the phone is set to.',
        }, style: Type.small.soft(context)),
      ],
    );
  }
}

/// Metres or feet, shown on a height this person cares about.
class _Heights extends ConsumerWidget {
  const _Heights();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    final trek = ref.watch(nextTripProvider)?.trek ?? ref.watch(liveTreksProvider).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Heights'),
        if (trek != null) ...[
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RollingNumber(
                    Format.altitudeValue(trek.high.altitudeM, feet: feet),
                    style: Type.figure(46, weight: 680).ink(context),
                    suffix: feet ? ' ft' : ' m',
                    suffixStyle: Type.figure(26, weight: 560).soft(context),
                    semanticsLabel: ref.altitude(trek.high.altitudeM),
                  ),
                ),
                const SizedBox(height: 4),
                Text('${trek.high.name}, ${trek.name}', style: Type.body.soft(context)),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Segments(
          options: const {false: 'Metres', true: 'Feet'},
          value: feet,
          onChanged: (feet) =>
              ref.read(settingsProvider.notifier).change((s) => s.copyWith(feet: feet)),
        ),
      ],
    );
  }
}

class _Feel extends ConsumerWidget {
  const _Feel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final change = ref.read(settingsProvider.notifier).change;
    // The phone's own wish counts as well, and cannot be overruled here.
    final phoneIsStill = View.of(context)
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Movement and touch'),
        RowGroup(
          children: [
            _SwitchRow(
              icon: Icons.motion_photos_off_outlined,
              title: 'Less movement',
              detail: phoneIsStill
                  ? 'Your phone already asks every app to hold still.'
                  : 'Scenery holds still and pages no longer slide.',
              on: settings.reduceMotion || phoneIsStill,
              onChanged: phoneIsStill ? null : (on) => change((s) => s.copyWith(reduceMotion: on)),
            ),
            _SwitchRow(
              icon: Icons.vibration_rounded,
              title: 'Touch feedback',
              detail: 'A small tap in the hand when something lands.',
              on: settings.haptics,
              onChanged: (on) {
                change((s) => s.copyWith(haptics: on));
                // Said in its own language, once the app has heard it.
                if (on) WidgetsBinding.instance.addPostFrameCallback((_) => Haptics.land());
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// What the app may ask of the phone and the internet.
class _Phone extends ConsumerWidget {
  const _Phone();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(settingsProvider.select((s) => s.liveWeather));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Weather and reminders'),
        RowGroup(
          children: [
            _SwitchRow(
              icon: live ? Icons.cloud_outlined : Icons.cloud_off_outlined,
              title: 'Live forecast',
              detail: live
                  ? 'Comes from Open-Meteo. It is sent the position and height of the trek, '
                        'nothing about you.'
                  : 'Nothing is sent. You see what is usual for the month instead.',
              on: live,
              onChanged: (on) =>
                  ref.read(settingsProvider.notifier).change((s) => s.copyWith(liveWeather: on)),
            ),
            const ReminderRow(),
          ],
        ),
      ],
    );
  }
}

class _Account extends ConsumerWidget {
  const _Account();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    // For the moment between signing out and the door.
    if (me == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Account'),
        RowGroup(
          children: [
            TrailRow(
              icon: Icons.swap_horiz_rounded,
              title: 'Switch account',
              detail: 'You are ${me.name}, ${me.role.label.toLowerCase()}',
              onTap: () => showAccountSwitcher(context),
            ),
            TrailRow(
              icon: Icons.logout_rounded,
              title: 'Sign out',
              detail: 'What you did stays on this phone',
              trailing: const SizedBox.shrink(),
              onTap: () => ref.read(sessionProvider.notifier).signOut(),
            ),
          ],
        ),
      ],
    );
  }
}

class _Demo extends ConsumerWidget {
  const _Demo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final age = ref.watch(worldAgeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('This demo'),
        RowGroup(
          children: [
            TrailRow(
              icon: Icons.play_circle_outline_rounded,
              title: 'Watch the welcome again',
              detail: 'Signs you out first',
              onTap: () {
                final router = GoRouter.of(context);
                ref.read(sessionProvider.notifier).signOut();
                router.go(Routes.welcome);
              },
            ),
            TrailRow(
              icon: Icons.restart_alt_rounded,
              title: 'Start the demo afresh',
              // By then the batch that is "on the trail today" is long home.
              detail: age > 3
                  ? 'Its trips were laid out ${Format.days(age)} ago and are getting old'
                  : 'Everybody back to where they began',
              onTap: () => showResetSheet(context),
            ),
            TrailRow(
              icon: Icons.info_outline_rounded,
              title: 'About and credits',
              detail: 'Where the facts come from, and what is made up',
              onTap: () => context.push(Routes.credits),
            ),
          ],
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.on,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool on;

  /// Null when somebody else has already decided.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: TrailRow(
      icon: icon,
      title: title,
      detail: detail,
      trailing: Switch(value: on, onChanged: onChanged),
      onTap: onChanged == null ? null : () => onChanged!(!on),
    ),
  );
}
