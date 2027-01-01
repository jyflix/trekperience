import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/theme/palette.dart';
import '../core/theme/theme.dart';
import '../data/store/settings.dart';
import '../data/store/users.dart';
import 'role_arrival.dart';
import 'router.dart';
import 'routes.dart';

class TrekperienceApp extends ConsumerWidget {
  const TrekperienceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsProvider);
    Haptics.enabled = settings.haptics;

    // The same person with a different role: they have been promoted, or an
    // admin has just said yes.
    ref.listen(currentUserProvider, (was, now) {
      if (was == null || now == null || was.id != now.id || was.role == now.role) return;
      ref.read(roleChangeProvider.notifier).from(was.role);
      router.push(Routes.roleArrival);
    });

    return MaterialApp.router(
      title: 'Trekperience',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: TrailTheme.day,
      darkTheme: TrailTheme.dark,
      themeMode: ThemeMode.values.byName(settings.themeMode),
      themeAnimationDuration: TrailTheme.repaint,
      themeAnimationCurve: Motion.ascend,
      scrollBehavior: const _Scroll(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: TrailTheme.bars(context.palette),
          child: MediaQuery(
            data: media.copyWith(
              disableAnimations: media.disableAnimations || settings.reduceMotion,
              textScaler: media.textScaler.clamp(maxScaleFactor: 1.6),
            ),
            child: child!,
          ),
        );
      },
    );
  }
}

/// Lets a mouse or trackpad drag the way a finger does, for desktop previews.
class _Scroll extends MaterialScrollBehavior {
  const _Scroll();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
