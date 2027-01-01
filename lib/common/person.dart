import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui/layout.dart';
import '../core/ui/milestone.dart';
import '../data/store/users.dart';
import '../domain/domain.dart';

/// The avatar of whoever has [userId]. Someone who has left shows as a bare
/// stone.
class PersonAvatar extends ConsumerWidget {
  const PersonAvatar(this.userId, {this.size = 44, super.key});

  final String userId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userByIdProvider(userId));
    return Avatar(initials: user?.initials ?? '?', role: user?.role ?? Role.explorer, size: size);
  }
}

/// A person on one line.
class PersonRow extends StatelessWidget {
  const PersonRow({required this.user, this.detail, this.trailing, this.onTap, super.key});

  final AppUser user;
  final String? detail;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TrailRow(
    leading: Avatar(initials: user.initials, role: user.role),
    title: user.name,
    detail: detail ?? [user.role.label, if (user.city.isNotEmpty) user.city].join(', '),
    trailing: trailing,
    onTap: onTap,
  );
}
