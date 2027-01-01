import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/fade.dart';
import '../core/motion/motion.dart';
import '../core/scenery/scene_spec.dart';
import '../core/theme/space.dart';
import '../core/ui/layout.dart';
import '../data/store/users.dart';
import '../domain/role.dart';
import '../features/admin/admin_overview_screen.dart';
import '../features/discover/home_screen.dart';
import '../features/intro/explorer_home_screen.dart';
import '../features/leader/leader_today_screen.dart';
import '../features/organiser/organiser_home_screen.dart';
import 'routes.dart';

/// The home tab is the one place where every role lands somewhere different.
class RoleHome extends ConsumerWidget {
  const RoleHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(roleProvider);
    return AnimatedSwitcher(
      duration: Motion.settle,
      transitionBuilder: plainFade,
      child: KeyedSubtree(
        key: ValueKey(role),
        child: switch (role) {
          Role.explorer => const ExplorerHomeScreen(),
          Role.member => const HomeScreen(),
          Role.leader => const LeaderTodayScreen(),
          Role.organiser => const OrganiserHomeScreen(),
          Role.admin => const AdminOverviewScreen(),
        },
      ),
    );
  }
}

/// A link that leads nowhere.
class LostScreen extends StatelessWidget {
  const LostScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: Space.pageOf(context),
          child: EmptyState(
            title: 'The trail ends here',
            message: 'This link does not lead anywhere. It may have been moved.',
            action: 'Go home',
            onAction: () => context.go(Routes.home),
            scene: const SceneSpec(
              seed: 44,
              land: Landform.rolling,
              ground: Ground.meadow,
              air: Air.mist,
              flora: Flora.conifer,
              hour: 6.8,
            ),
          ),
        ),
      ),
    ),
  );
}
