import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../core/motion/ascend.dart';
import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/space.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/ui/layout.dart';
import '../core/ui/milestone.dart';
import '../data/store/guard.dart';
import '../data/store/session.dart';
import '../data/store/users.dart';
import '../domain/domain.dart';

/// One demo account per role, in the order of [Role].
const demoAccounts = ['u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir'];

/// Lets someone look at the app as any role. Also opens from a long press on
/// the You tab.
Future<void> showAccountSwitcher(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'See the app as someone else',
  builder: (sheet) => Consumer(
    builder: (_, ref, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Each cap is a role. Everything stays on this phone, so what one of them does, the others see.',
          style: Type.body.soft(sheet),
        ),
        const SizedBox(height: 22),
        StoneRow(
          selected: ref.watch(currentUserProvider)?.id,
          onPick: (user) {
            Navigator.of(sheet).pop();
            switchAccount(context, ref, user.id);
          },
        ),
        const SizedBox(height: 22),
        QuietButton(
          label: 'Sign out',
          icon: Icons.logout_rounded,
          expand: true,
          onPressed: () {
            Navigator.of(sheet).pop();
            ref.read(sessionProvider.notifier).signOut();
          },
        ),
      ],
    ),
  ),
);

/// Signs in as [userId] and starts again from their home.
void switchAccount(BuildContext context, WidgetRef ref, String userId) {
  final router = GoRouter.of(context);
  try {
    ref.read(sessionProvider.notifier).signInAs(userId);
    Haptics.land();
    router.go(Routes.home);
  } on StoreRefusal catch (e) {
    showToast(context, e.message);
  }
}

/// The demo accounts as a row of milestones by the road, or one below the other
/// with their full names where the letters are too large to stand under a stone.
class StoneRow extends ConsumerWidget {
  const StoneRow({required this.onPick, this.selected, super.key});

  final String? selected;
  final ValueChanged<AppUser> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = [for (final id in demoAccounts) ?ref.watch(userByIdProvider(id))];
    final large = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    return LayoutBuilder(
      builder: (context, box) {
        if (large || box.maxWidth < 300) return _list(people);
        const gap = 9.0;
        final w = (box.maxWidth - gap * (people.length - 1)) / people.length;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, user) in people.indexed) ...[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(
                width: w,
                child: Ascend(
                  order: i,
                  rise: 40,
                  child: _Person(
                    user: user,
                    width: w,
                    here: user.id == selected,
                    onTap: () => onPick(user),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _list(List<AppUser> people) => RowGroup(
    children: [
      for (final user in people)
        TrailRow(
          leading: RoadStone(
            cap: user.role.cap,
            width: 42,
            seed: user.role.index + 2,
            child: Text(user.initials, style: Type.figure(30).copyWith(color: StonePaint.ink)),
          ),
          title: user.name,
          detail: user.role.label,
          selected: user.id == selected,
          onTap: () => onPick(user),
        ),
    ],
  );
}

class _Person extends StatelessWidget {
  const _Person({required this.user, required this.width, required this.here, required this.onTap});

  final AppUser user;
  final double width;
  final bool here;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    selected: here,
    depth: .07,
    focusRadius: Corners.controlAll,
    label: '${user.name}, ${user.role.label}',
    child: Column(
      children: [
        RoadStone(
          cap: user.role.cap,
          width: width,
          seed: user.role.index + 2,
          onCap: here ? Icon(Icons.check_rounded, color: user.role.onCap, size: 30) : null,
          child: Text(user.initials, style: Type.figure(30).copyWith(color: StonePaint.ink)),
        ),
        const SizedBox(height: 7),
        Text(
          user.firstName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Type.smallStrong.ink(context),
        ),
        Text(
          user.role == Role.leader ? 'Leader' : user.role.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Type.caption.soft(context),
        ),
      ],
    ),
  );
}
