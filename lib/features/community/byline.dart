import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/person.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Who wrote something, from where, and how long ago.
class Byline extends ConsumerWidget {
  const Byline({required this.authorId, required this.at, this.trekId, this.size = 42, super.key});

  Byline.of(Post post, {bool named = true, this.size = 42, super.key})
    : authorId = post.authorId,
      at = post.at,
      trekId = named ? post.trekId : null;

  final String authorId;
  final DateTime at;

  /// The trek it is about, unless that is written somewhere more visible.
  final String? trekId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userByIdProvider(authorId));
    final trek = trekId == null ? null : ref.watch(trekByIdProvider(trekId!));
    final place = trek?.name ?? user?.city ?? '';
    return Row(
      children: [
        PersonAvatar(authorId, size: size),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SnugText(
                nameOf(user),
                lines: null,
                style: Type.bodyStrong.copyWith(height: 1.2).ink(context),
              ),
              const SizedBox(height: 2),
              SnugText(
                [
                  // Yellow and orange caps are ordinary trekkers. The others
                  // carry weight, so they are also said in words.
                  if (user != null && user.role.index > Role.member.index) user.role.label,
                  if (place.isNotEmpty) place,
                  // Held together, so a line never ends in "3 h".
                  Format.ago(at, ref.watch(clockProvider)()).replaceAll(' ', '\u00A0'),
                ].join('  ·  '),
                lines: null,
                style: Type.small.soft(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Posts outlive accounts.
String nameOf(AppUser? user) => user?.name ?? 'Someone who has left';
