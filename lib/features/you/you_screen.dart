import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/account_switcher.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/journal.dart';
import '../../data/store/notices.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'you_desk.dart';
import 'you_header.dart';
import 'you_walks.dart';

/// The You tab: your milestone, then what your role has to show, then the rest.
class YouScreen extends ConsumerWidget {
  const YouScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    // For the moment between signing out and the door.
    if (me == null) return const TabPage(title: 'You');
    return TabPage(
      header: YouHeader(user: me),
      children: Ascend.all([
        _NameLine(me: me),
        if (me.suspended) const _Paused(),
        ...switch (me.role) {
          Role.explorer => const [RoadToReady()],
          Role.member => const [PassportSlip(), JournalStrip()],
          Role.leader => const [PassportSlip(), JournalStrip(), Certificates()],
          Role.organiser => const [CompanyDesk()],
          Role.admin => const [PlatformDesk()],
        },
        const _Everything(),
        const _About(),
      ]),
    );
  }
}

/// What can be done about the stone above: change what it says, or whose it is.
class _NameLine extends StatelessWidget {
  const _NameLine({required this.me});

  final AppUser me;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        QuietButton(
          label: 'Edit profile',
          icon: Icons.edit_outlined,
          onPressed: () => context.push(Routes.editProfile),
        ),
        QuietButton(
          label: 'Switch account',
          icon: Icons.swap_horiz_rounded,
          onPressed: () => showAccountSwitcher(context),
        ),
      ],
    ),
  );
}

class _Paused extends ConsumerWidget {
  const _Paused();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final why = ref
        .watch(myNoticesProvider)
        .where((notice) => notice.title == 'Your account is paused')
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Panel(
        color: c.warnWash,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.pause_circle_outline_rounded, color: c.warn, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your account is paused', style: Type.heading.ink(context)),
                  const SizedBox(height: 4),
                  Text(
                    why?.body ?? 'You can look around and send an SOS, nothing else for now.',
                    style: Type.body.ink(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The places everybody has, each with the one thing worth knowing before
/// opening it.
class _Everything extends ConsumerWidget {
  const _Everything();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guard = ref.watch(guardProvider);
    final me = guard.user?.id ?? '';
    final unread = [
      for (final notice in ref.watch(myNoticesProvider))
        if (!notice.isReadBy(me)) notice.title,
    ];
    final stamps = ref.watch(passportProvider).stamps.length;
    final canWalk = RolePolicy.can(guard.role, Permission.trackTreks);
    final plansTreks = canWalk || guard.role == Role.explorer;
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: RowGroup(
        children: [
          if (plansTreks)
            TrailRow(
              icon: Icons.confirmation_number_outlined,
              title: 'Trips',
              detail: _tripLine(ref),
              onTap: () => context.push(Routes.trips),
            ),
          TrailRow(
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            detail: unread.isEmpty
                ? 'Nothing new'
                : '${unread.length} new. The last one: ${unread.first}',
            onTap: () => context.push(Routes.notifications),
          ),
          TrailRow(
            icon: Icons.bookmark_border_rounded,
            title: 'Saved treks',
            detail: _savedLine(ref),
            onTap: () => context.push(Routes.saved),
          ),
          if (plansTreks)
            TrailRow(
              icon: Icons.backpack_outlined,
              title: 'Prepare',
              detail: 'Packing, permits, training and lessons',
              onTap: () => context.push(Routes.prepare),
            ),
          // Members and leaders have both at the top of the page.
          if (!canWalk && (guard.role == Role.explorer || stamps > 0))
            TrailRow(
              icon: Icons.menu_book_rounded,
              title: 'Passport',
              detail: stamps == 0 ? 'Empty until your first trek' : Format.plural(stamps, 'stamp'),
              onTap: () => context.push(Routes.passport),
            ),
          if (canWalk)
            TrailRow(
              icon: Icons.assignment_ind_outlined,
              title: guard.role == Role.leader ? 'Become an organiser' : 'Lead or organise treks',
              detail: 'What is needed, and how to apply',
              onTap: () => context.push(Routes.apply),
            ),
        ],
      ),
    );
  }

  String _tripLine(WidgetRef ref) {
    final next = ref.watch(nextTripProvider);
    if (next == null) return 'None planned';
    final days = next.daysToGo(ref.watch(todayProvider));
    return switch (days) {
      < 0 => '${next.trek.name}, you are on it now',
      0 => '${next.trek.name} starts today',
      1 => '${next.trek.name} starts tomorrow',
      _ => '${next.trek.name} in ${Format.days(days)}',
    };
  }

  String _savedLine(WidgetRef ref) {
    final names = [
      for (final id in ref.watch(savedTreksProvider)) ?ref.watch(trekByIdProvider(id))?.name,
    ];
    return switch (names) {
      [] => 'None yet',
      [final one] => one,
      [final one, final two] => '$one and $two',
      _ => '${names[0]}, ${names[1]} and ${names.length - 2} more',
    };
  }
}

class _About extends StatelessWidget {
  const _About();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: RowGroup(
      children: [
        TrailRow(
          icon: Icons.call_outlined,
          title: 'Helplines',
          detail: '112, and the rescue numbers of each state',
          onTap: () => context.push(Routes.helplines),
        ),
        TrailRow(
          icon: Icons.settings_outlined,
          title: 'Settings',
          detail: 'Appearance, units, weather, demo',
          onTap: () => context.push(Routes.settings),
        ),
        TrailRow(
          icon: Icons.info_outline_rounded,
          title: 'About and credits',
          detail: 'Where the facts come from',
          onTap: () => context.push(Routes.credits),
        ),
      ],
    ),
  );
}
