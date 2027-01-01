import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/announcement_banner.dart';
import '../../common/help_button.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../domain/domain.dart' show Role;
import 'desk_data.dart';
import 'flag_band.dart';
import 'india_now.dart';
import 'overview_alarm.dart';
import 'overview_parts.dart';

/// The admin's morning: is anyone in trouble, what is waiting, and how India
/// looks today.
///
/// On most days the range lies still and the header says so. When a call comes
/// in, the scene gives way to it.
class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final open = ref.watch(deskIncidentsProvider);
    final (title, detail) = deskVerdict(open, ref.watch(lastIncidentProvider), now);
    return TabPage(
      header: SceneHeader(
        scene: Role.admin.scene,
        hour: now.hour + now.minute / 60,
        height: open.isEmpty ? 330 : 214,
        kicker: Text(Format.day(now)),
        title: title,
        detail: detail,
        actions: [
          const HelpButton(),
          RoundAction(
            icon: Icons.notifications_none_rounded,
            label: 'Notifications',
            badge: ref.watch(unreadCountProvider),
            onScene: true,
            onPressed: () => context.push(Routes.notifications),
          ),
        ],
      ),
      children: [
        const SizedBox(height: 14),
        if (open.isNotEmpty) ...[Ascend(child: OverviewAlarm(open)), const SizedBox(height: 14)],
        const FlagBands(),
        const Announcements(),
        const SectionTitle('Waiting for you', padding: EdgeInsets.only(top: 18, bottom: 12)),
        const WaitingList(),
        const SectionTitle('India right now'),
        const IndiaNow(),
        const SectionTitle('This week'),
        const PulseFigures(),
        const SectionTitle('Takings by month'),
        const MonthlyTakings(),
        const SectionTitle('Keeping things running'),
        const AdminRooms(),
      ],
    );
  }
}
