import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../common/asks_first.dart';
import '../common/open_route.dart';
import '../core/motion/pages.dart';
import '../data/live/live_trek.dart';
import '../data/store/guard.dart';
import '../data/store/session.dart';
import '../data/store/users.dart';
import '../domain/domain.dart';
import '../features/admin/approvals_screen.dart';
import '../features/admin/audit_screen.dart';
import '../features/admin/broadcast_screen.dart';
import '../features/admin/controls_screen.dart';
import '../features/admin/moderation_screen.dart';
import '../features/admin/people_screen.dart';
import '../features/admin/person_screen.dart';
import '../features/admin/safety_desk_screen.dart';
import '../features/booking/batch_room_screen.dart';
import '../features/booking/booking_flow_screen.dart';
import '../features/booking/pass_screen.dart';
import '../features/booking/split_screen.dart';
import '../features/booking/trips_screen.dart';
import '../features/community/buddies_screen.dart';
import '../features/community/campfire_screen.dart';
import '../features/community/compose_screen.dart';
import '../features/community/post_screen.dart';
import '../features/discover/compare_screen.dart';
import '../features/discover/explore_screen.dart';
import '../features/discover/long_weekends_screen.dart';
import '../features/discover/saved_screen.dart';
import '../features/discover/season_dial_screen.dart';
import '../features/intro/match_quiz_screen.dart';
import '../features/intro/onboarding_screen.dart';
import '../features/intro/sign_in_screen.dart';
import '../features/intro/splash_screen.dart';
import '../features/intro/trail_ready_screen.dart';
import '../features/leader/briefing_screen.dart';
import '../features/leader/field_screen.dart';
import '../features/leader/headcount_screen.dart';
import '../features/leader/health_round_screen.dart';
import '../features/leader/incident_screen.dart';
import '../features/leader/leader_incidents_screen.dart';
import '../features/leader/roster_screen.dart';
import '../features/leader/scan_screen.dart';
import '../features/organiser/assign_leaders_screen.dart';
import '../features/organiser/batch_editor_screen.dart';
import '../features/organiser/batches_screen.dart';
import '../features/organiser/bookings_desk_screen.dart';
import '../features/organiser/catalogue_screen.dart';
import '../features/organiser/payouts_screen.dart';
import '../features/organiser/trek_studio_screen.dart';
import '../features/prepare/learn_screen.dart';
import '../features/prepare/lesson_screen.dart';
import '../features/prepare/packing_screen.dart';
import '../features/prepare/permits_screen.dart';
import '../features/prepare/prepare_screen.dart';
import '../features/prepare/training_screen.dart';
import '../features/sky/sky_screen.dart';
import '../features/trail/altitude_check_screen.dart';
import '../features/trail/compass_screen.dart';
import '../features/trail/lantern_screen.dart';
import '../features/trail/recap_screen.dart';
import '../features/trail/sos_screen.dart';
import '../features/trail/trail_screen.dart';
import '../features/trek/route_map_screen.dart';
import '../features/trek/trek_detail_screen.dart';
import '../features/trek/weather_screen.dart';
import '../features/you/apply_role_screen.dart';
import '../features/you/certificate_screen.dart';
import '../features/you/credits_screen.dart';
import '../features/you/edit_profile_screen.dart';
import '../features/you/helplines_screen.dart';
import '../features/you/journal_entry_screen.dart';
import '../features/you/journal_screen.dart';
import '../features/you/notifications_screen.dart';
import '../features/you/passport_screen.dart';
import '../features/you/settings_screen.dart';
import '../features/you/you_screen.dart';
import 'role_arrival.dart';
import 'role_home.dart';
import 'role_shell.dart';
import 'routes.dart';
import 'tabs.dart';

/// Every screen, where it lives and who may open it.
///
/// Permissions are checked here as well as in the store: a link in an old
/// notice must not open a desk someone no longer sits at.
final routerProvider = Provider<GoRouter>((ref) {
  final changed = ValueNotifier(0), root = GlobalKey<NavigatorState>(debugLabel: 'root');
  late final GoRouter router;

  // A tab can go with the old role, and every page that lies over it would go as
  // well. They may be calling for help on one of those, so it waits until they
  // are back on it.
  bool isOld(String tab) =>
      Tabs.all.any((t) => t.path == tab) &&
      !Tabs.of(ref.read(roleProvider)).any((t) => t.path == tab);
  bool isCovered(String tab) {
    final open = router.routerDelegate.currentConfiguration;
    return open.uri.path == tab && open.matches.length > 1;
  }

  ref
    ..onDispose(changed.dispose)
    ..listen(sessionProvider, (_, _) => changed.value++)
    ..listen(roleProvider, (_, _) {
      final tab = router.routerDelegate.currentConfiguration.uri.path;
      // What was opened on a desk they no longer sit at does not stay either.
      if (isOld(tab) && !isCovered(tab)) {
        root.currentState?.popUntil((top) => top.settings is Page);
      }
      changed.value++;
    });

  GoRoute page(
    String path,
    Widget Function(GoRouterState state) build, {
    Permission? needs,
    bool Function()? unless,
    bool fog = false,
  }) => GoRoute(
    path: path,
    parentNavigatorKey: root,
    redirect: needs == null
        ? null
        : (_, _) =>
              ref.read(guardProvider).can(needs) || (unless?.call() ?? false) ? null : Routes.home,
    pageBuilder: (context, state) {
      final child = build(state), key = _keyOf(state);
      return fog
          ? FogPage(key: key, name: state.name, child: child)
          : AscendPage(key: key, name: state.name, child: child);
    },
  );

  Widget tabRoot(String path) => switch (path) {
    Routes.home => const RoleHome(),
    Routes.explore => const ExploreScreen(),
    Routes.learn => const LearnScreen(),
    Routes.trail => const TrailScreen(),
    Routes.campfire => const CampfireScreen(),
    Routes.you => const YouScreen(),
    Routes.roster => const RosterScreen(),
    Routes.field => const FieldScreen(),
    Routes.incidents => const LeaderIncidentsScreen(),
    Routes.batches => const BatchesScreen(),
    Routes.desk => const BookingsDeskScreen(),
    Routes.catalogue => const CatalogueScreen(),
    Routes.approvals => const ApprovalsScreen(),
    Routes.safety => const SafetyDeskScreen(),
    Routes.people => const PeopleScreen(),
    _ => throw StateError('No screen for tab $path'),
  };

  String id(GoRouterState s) => s.pathParameters['id']!;

  router = GoRouter(
    navigatorKey: root,
    initialLocation: Routes.splash,
    refreshListenable: changed,
    errorBuilder: (_, _) => const LostScreen(),
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final at = state.matchedLocation;
      if (!session.isSignedIn) {
        if (_openToAll.contains(at)) return null;
        return session.sawWelcome ? Routes.signIn : Routes.welcome;
      }
      if (at == Routes.welcome || at == Routes.signIn) return Routes.home;
      // A tab that belongs to another role: some are open to everyone.
      if (isOld(at) && !isCovered(at)) {
        return Tabs.openToVisit.contains(at) ? Routes.visit(at) : Routes.home;
      }
      return null;
    },
    routes: [
      page(Routes.splash, (_) => const SplashScreen(), fog: true),
      page(Routes.welcome, (_) => const OnboardingScreen(), fog: true),
      page(Routes.welcomeAgain, (_) => const OnboardingScreen(), fog: true),
      page(Routes.signIn, (_) => const SignInScreen(), fog: true),
      page(Routes.match, (_) => const MatchQuizScreen()),
      page(
        Routes.trailReady,
        (s) => TrailReadyScreen(
          step: s.uri.queryParameters['step'],
          trekId: s.uri.queryParameters['trek'],
        ),
      ),
      page(
        Routes.roleArrival,
        (s) => RoleArrivalScreen(trekId: s.uri.queryParameters['trek']),
        fog: true,
      ),

      StatefulShellRoute(
        parentNavigatorKey: root,
        pageBuilder: (context, state, shell) => FogPage(
          key: state.pageKey,
          child: RoleShell(shell: shell),
        ),
        navigatorContainerBuilder: (context, shell, children) =>
            TabStage(index: shell.currentIndex, children: children),
        branches: [
          for (final tab in Tabs.all)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: tab.path,
                  pageBuilder: (_, state) =>
                      NoTransitionPage(key: state.pageKey, child: tabRoot(tab.path)),
                  routes: [
                    // Under home, so that there is always a way back to it.
                    if (tab == Tabs.home)
                      for (final path in Tabs.openToVisit)
                        page(
                          'visit$path',
                          (_) => tabRoot(path),
                          needs: path == Routes.trail ? Permission.trackTreks : null,
                          // A walk outlasts the role it was begun in.
                          unless: () => ref.read(myLiveTrekProvider).isOn,
                        ),
                  ],
                ),
              ],
            ),
        ],
      ),

      page(Routes.season, (_) => const SeasonDialScreen()),
      page(Routes.longWeekends, (_) => const LongWeekendsScreen()),
      page(Routes.saved, (_) => const SavedScreen()),
      page(
        '/compare',
        (s) => CompareScreen(a: s.uri.queryParameters['a'], b: s.uri.queryParameters['b']),
      ),
      page('/trek/:id', (s) => TrekDetailScreen(trekId: id(s))),
      page('/trek/:id/route', (s) => RouteMapScreen(trekId: id(s))),
      page('/trek/:id/weather', (s) => WeatherScreen(trekId: id(s))),

      page(
        '/trek/:id/book',
        (s) => BookingFlowScreen(trekId: id(s), batchId: s.uri.queryParameters['batch']),
      ),
      page(Routes.trips, (_) => const TripsScreen()),
      page('/trips/:id', (s) => PassScreen(bookingId: id(s))),
      page(
        '/trips/:id/split',
        (s) => SplitScreen(bookingId: id(s)),
        needs: Permission.splitExpenses,
      ),
      page('/batch/:id/room', (s) => BatchRoomScreen(batchId: id(s))),

      page(Routes.sos, (_) => const SosScreen(), fog: true),
      page(Routes.altitudeCheck, (_) => const AltitudeCheckScreen()),
      page(Routes.lantern, (_) => const LanternScreen(), fog: true),
      page(Routes.compass, (_) => const CompassScreen()),
      page('/sky', (s) => SkyScreen(trekId: s.uri.queryParameters['trek']), fog: true),
      page(Routes.helplines, (_) => const HelplinesScreen()),
      page('/recap/:id', (s) => RecapScreen(logId: id(s)), fog: true),

      page(Routes.prepare, (_) => const PrepareScreen()),
      page('/prepare/packing/:id', (s) => PackingScreen(trekId: id(s))),
      page('/prepare/permits/:id', (s) => PermitsScreen(trekId: id(s))),
      page(Routes.training, (_) => const TrainingScreen()),
      page('/lesson/:id', (s) => LessonScreen(lessonId: id(s))),

      page(Routes.compose, (_) => const ComposeScreen(), needs: Permission.postStories),
      page('/post/:id', (s) => PostScreen(postId: id(s))),
      page(Routes.buddies, (_) => const BuddiesScreen()),

      page(Routes.passport, (_) => const PassportScreen()),
      page(Routes.journal, (_) => const JournalScreen()),
      page('/journal/:id', (s) => JournalEntryScreen(logId: id(s))),
      page('/certificate/:id', (s) => CertificateScreen(logId: id(s)), fog: true),
      page(Routes.editProfile, (_) => const EditProfileScreen()),
      page(Routes.apply, (_) => const ApplyRoleScreen(), needs: Permission.applyForRole),
      page(Routes.notifications, (_) => const NotificationsScreen()),
      page(Routes.settings, (_) => const SettingsScreen()),
      page(Routes.credits, (_) => const CreditsScreen()),

      page(Routes.scan, (_) => const ScanScreen(), needs: Permission.checkInTrekkers, fog: true),
      page(
        '/leader/health/:id',
        (s) => HealthRoundScreen(batchId: id(s)),
        needs: Permission.logHealth,
      ),
      page(
        '/leader/headcount/:id',
        (s) => HeadcountScreen(batchId: id(s)),
        needs: Permission.checkInTrekkers,
      ),
      page(
        '/leader/briefing/:id',
        (s) => BriefingScreen(batchId: id(s)),
        needs: Permission.briefBatch,
      ),
      page('/incident/:id', (s) => IncidentScreen(incidentId: id(s))),

      page(Routes.newBatch, (_) => const BatchEditorScreen(), needs: Permission.manageBatches),
      page(
        '/organiser/batch/:id',
        (s) => BatchEditorScreen(batchId: id(s)),
        needs: Permission.manageBatches,
      ),
      page(Routes.studio, (_) => const TrekStudioScreen(), needs: Permission.submitTreks),
      page(Routes.assign, (_) => const AssignLeadersScreen(), needs: Permission.assignLeaders),
      page(Routes.payouts, (_) => const PayoutsScreen(), needs: Permission.viewRevenue),

      page('/admin/person/:id', (s) => PersonScreen(userId: id(s)), needs: Permission.managePeople),
      page(Routes.moderation, (_) => const ModerationScreen(), needs: Permission.moderate),
      page(Routes.broadcast, (_) => const BroadcastScreen(), needs: Permission.broadcast),
      page(Routes.controls, (_) => const ControlsScreen(), needs: Permission.manageFlags),
      page(Routes.audit, (_) => const AuditScreen(), needs: Permission.viewAudit),
    ],
  );
  router.routerDelegate.addListener(() {
    void soon(VoidCallback then) => scheduleMicrotask(() {
      if (ref.mounted) then();
    });

    final open = router.routerDelegate.currentConfiguration, tab = open.uri.path;
    if (isOld(tab) && !isCovered(tab)) soon(() => changed.value++);
    // All tabs are one page, below all others, and it cannot lie on top of them as
    // well. Whoever is sent to a tab from up there, say because an old notice tells
    // of something they may no longer open, leaves those pages for it.
    if (open.isNotEmpty && open.last is ImperativeRouteMatch) {
      final top = open.last.matchedLocation;
      if (Tabs.all.any((tab) => tab.path == top)) {
        // Not for a page they may not open, though, when something would be lost or
        // they are calling for help.
        final before = open.remove(open.last);
        final stays = AsksFirst.wouldLose || isCallingForHelp(router);
        soon(() => stays ? router.restore(before) : openTab(router, top));
      }
    }
  });
  ref.onDispose(router.dispose);
  return router;
});

/// Whether the page for an SOS is open, on top or under another one.
bool isCallingForHelp(GoRouter router) => router.routerDelegate.currentConfiguration.matches.any(
  (page) => page.matchedLocation == Routes.sos,
);

/// What makes one page a different page from another.
///
/// By itself the router goes by the pattern, so a link from `/trek/a` to
/// `/trek/b` would keep the page and everything in its state and change only the
/// id. Its own key stays part of this one: the same trek can be open twice.
LocalKey _keyOf(GoRouterState state) =>
    ValueKey((state.pageKey, state.matchedLocation, state.uri.query));

/// Screens that work before anyone signs in. Help is among them on purpose.
const _openToAll = {
  Routes.splash,
  Routes.welcome,
  Routes.signIn,
  Routes.helplines,
  Routes.sos,
  Routes.lantern,
  Routes.compass,
  '/sky',
};
