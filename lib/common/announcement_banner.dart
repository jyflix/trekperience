import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/grow.dart';
import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/space.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/util/format.dart';
import '../data/store/clock.dart';
import '../data/store/notices.dart';
import '../domain/domain.dart';
import 'heights.dart';
import 'paused_note.dart';

/// Notices from the people who run the app, for whoever is signed in. Takes no
/// room when there are none.
class Announcements extends ConsumerWidget {
  const Announcements({this.padding = const EdgeInsets.only(bottom: 12), super.key});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(activeAnnouncementsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PausedNote(padding: padding),
        for (final a in all)
          Padding(key: ValueKey(a.id), padding: padding, child: AnnouncementCard(a)),
      ],
    );
  }
}

/// One announcement: the title always, the rest when tapped.
class AnnouncementCard extends ConsumerStatefulWidget {
  const AnnouncementCard(this.announcement, {super.key});

  final Announcement announcement;

  @override
  ConsumerState<AnnouncementCard> createState() => _AnnouncementCardState();
}

class _AnnouncementCardState extends ConsumerState<AnnouncementCard> {
  late bool _open = widget.announcement.level == AdvisoryLevel.alert;

  @override
  Widget build(BuildContext context) {
    final a = widget.announcement;
    final c = context.palette;
    final (tone, icon) = switch (a.level) {
      AdvisoryLevel.info => (Tone.info, Icons.campaign_outlined),
      AdvisoryLevel.advisory => (Tone.warn, Icons.warning_amber_rounded),
      AdvisoryLevel.alert => (Tone.danger, Icons.report_outlined),
    };
    final (wash, ink) = tone.of(c);
    return Pressable(
      onTap: () => setState(() => _open = !_open),
      depth: .012,
      focusRadius: Corners.cardAll,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        decoration: BoxDecoration(color: wash, borderRadius: Corners.cardAll),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: ink, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Grow(
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: a.title,
                        children: [
                          if (a.isSample)
                            TextSpan(text: '  Sample notice', style: Type.caption.soft(context)),
                        ],
                      ),
                      style: Type.bodyStrong.copyWith(color: c.ink, height: 1.3),
                    ),
                    if (_open) ...[
                      const SizedBox(height: 5),
                      HeightText(a.body, style: Type.small.ink(context)),
                      const SizedBox(height: 8),
                      Text(
                        '${a.level.label} from ${a.byName}, ${Format.ago(a.at, ref.watch(clockProvider)())}',
                        style: Type.caption.soft(context),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _open ? .5 : 0,
              duration: Motion.base,
              child: Icon(Icons.expand_more_rounded, color: ink, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}
