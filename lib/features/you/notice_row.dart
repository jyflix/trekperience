import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';
import 'notice_sun.dart';

extension NoticeWords on NoticeKind {
  String get plural => switch (this) {
    NoticeKind.booking => 'Trips',
    NoticeKind.batch => 'Batches',
    NoticeKind.safety => 'Safety',
    NoticeKind.community => 'Campfire',
    NoticeKind.role => 'Roles',
    NoticeKind.tip => 'Tips',
  };

  IconData get icon => switch (this) {
    NoticeKind.booking => Icons.confirmation_number_outlined,
    NoticeKind.batch => Icons.groups_outlined,
    NoticeKind.safety => Icons.health_and_safety_outlined,
    NoticeKind.community => Icons.local_fire_department_outlined,
    NoticeKind.role => Icons.assignment_ind_outlined,
    NoticeKind.tip => Icons.lightbulb_outline_rounded,
  };
}

/// One notice. Tapping opens what it is about, a swipe only marks it as read.
class NoticeRow extends StatelessWidget {
  const NoticeRow({
    required this.notice,
    required this.isNew,
    required this.when,
    required this.wait,
    required this.onOpen,
    required this.onRead,
    super.key,
  });

  final Notice notice;
  final bool isNew;
  final String when;
  final Duration wait;
  final VoidCallback onOpen;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          if (isNew) const CustomSemanticsAction(label: 'Mark as read'): onRead,
        },
        child: Dismissible(
          key: ValueKey(notice.id),
          direction: isNew ? DismissDirection.horizontal : DismissDirection.none,
          dismissThresholds: const {
            DismissDirection.startToEnd: .24,
            DismissDirection.endToStart: .24,
          },
          background: const _Behind(Alignment.centerLeft),
          secondaryBackground: const _Behind(Alignment.centerRight),
          // It is only read, not thrown away, so it always comes back.
          confirmDismiss: (_) async {
            Haptics.land();
            onRead();
            return false;
          },
          child: ColoredBox(
            color: c.ground,
            child: Pressable(
              onTap: onOpen,
              depth: .015,
              label:
                  '${isNew ? 'New. ' : ''}${notice.title}. ${notice.body} '
                  '${notice.kind.plural}, $when',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.gutter, vertical: 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: NoticeSun(up: isNew, wait: wait),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            notice.title,
                            style: (isNew ? Type.bodyStrong : Type.body).copyWith(
                              color: isNew ? c.ink : c.inkSoft,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(notice.body, style: Type.small.soft(context)),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Icon(notice.kind.icon, size: 15, color: c.inkSoft),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${notice.kind.plural}, $when',
                                  style: Type.caption.soft(context),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (notice.route != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, top: 11),
                        child: Icon(Icons.chevron_right_rounded, size: 22, color: c.inkFaint),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Behind extends StatelessWidget {
  const _Behind(this.side);

  final Alignment side;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ColoredBox(
      color: c.sunWash,
      child: Align(
        alignment: side,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.done_rounded, size: 24, color: c.sunInk),
              const SizedBox(height: 2),
              Text('Read', style: Type.caption.copyWith(color: c.sunInk)),
            ],
          ),
        ),
      ),
    );
  }
}
