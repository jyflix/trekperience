import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/motion/second_tap.dart';
import '../core/theme/palette.dart';
import '../core/theme/theme.dart';
import '../core/ui/layout.dart';
import '../data/store/clock.dart';
import '../data/store/session.dart';
import '../data/store/settings.dart';
import '../data/store/users.dart';
import '../domain/role.dart';
import 'role_arrival.dart';
import 'router.dart';
import 'routes.dart';
import 'ways_in.dart';

class TrekperienceApp extends ConsumerStatefulWidget {
  const TrekperienceApp({super.key});

  @override
  ConsumerState<TrekperienceApp> createState() => _TrekperienceAppState();
}

class _TrekperienceAppState extends ConsumerState<TrekperienceApp> {
  late final AppLifecycleListener _life;
  final _toasts = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    // On a trek the app stays open for days. What is on screen has to move
    // along with them: a page left open yesterday still said "tomorrow".
    _life = AppLifecycleListener(onResume: () => ref.invalidate(clockProvider));
    WaysIn(ref).open();
    ref.listenManual(currentUserProvider, fireImmediately: true, (was, now) {
      if (was?.id == now?.id && was?.role == now?.role) return;
      // What one person can undo is not for whoever has the phone next.
      if (_toasts.currentState case final toasts? when was?.id != now?.id) dropToasts(toasts);
      _greet();
    });
  }

  /// Shows the arrival screen to someone who is not what they were when they
  /// last looked: promoted just now, or while somebody else had the phone.
  Future<void> _greet() async {
    // Whoever signs somebody in sends them home in the same breath, and that
    // would sweep away what was already on top.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final router = ref.read(routerProvider);
    // Nobody who is calling for help has an eye for a new cap.
    await _untilHelpIsLeft(router);
    if (!mounted || ref.read(currentUserProvider) == null) return;
    final was = ref.read(seenRolesProvider.notifier).catchUp();
    if (was == null) return;
    ref.read(roleChangeProvider.notifier).from(was);
    // The splash would go home over it when its time is up. And nothing closes a
    // desk that is open already: one they no longer sit at would wait for them
    // under the arrival.
    if (router.state.uri.path == Routes.splash || _isAtAShutDesk(router)) router.go(Routes.home);
    // Whoever got trail-ready to book a trek is offered that one first.
    final under = router.state.uri;
    final wanted = under.path == Routes.trailReady && ref.read(roleProvider) == Role.member
        ? under.queryParameters['trek']
        : null;
    unawaited(router.push(wanted == null ? Routes.roleArrival : Routes.roleArrivalFor(wanted)));
  }

  bool _isAtAShutDesk(GoRouter router) => router.routerDelegate.currentConfiguration.matches.any(
    (page) => page.route.redirect?.call(context, router.state) is String,
  );

  Future<void> _untilHelpIsLeft(GoRouter router) async {
    while (isCallingForHelp(router)) {
      final moved = Completer<void>();
      void onMove() {
        if (!moved.isCompleted) moved.complete();
      }

      router.routerDelegate.addListener(onMove);
      await moved.future;
      router.routerDelegate.removeListener(onMove);
    }
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsProvider);
    Haptics.enabled = settings.haptics;

    return MaterialApp.router(
      title: 'Trekperience',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _toasts,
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
              // Android and iOS each have a wish of their own for this.
              disableAnimations:
                  media.disableAnimations || media.reduceMotion || settings.reduceMotion,
              // Twice the size is as far as Android goes, and what every page is
              // tested with on the smallest phone. iOS goes on to three times;
              // there the letters stop here rather than fall apart.
              textScaler: media.textScaler.clamp(maxScaleFactor: 2),
            ),
            child: SecondTap(child: child!),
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
