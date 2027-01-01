import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/announcement_banner.dart';
import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../domain/domain.dart';
import 'folding.dart';
import 'starting_points.dart';

/// The banners people see at this moment, and the ones that were taken back.
class ShowingNow extends ConsumerStatefulWidget {
  const ShowingNow({required this.onUseAgain, required this.onWrite, super.key});

  /// Starts a new message with the words of an old one.
  final ValueChanged<Announcement> onUseAgain;
  final VoidCallback onWrite;

  @override
  ConsumerState<ShowingNow> createState() => _ShowingNowState();
}

class _ShowingNowState extends ConsumerState<ShowingNow> {
  /// Withdrawn, and being folded away.
  final _leaving = <String>{};

  void _withdraw(Announcement item) {
    setState(() => _leaving.add(item.id));
    if (attemptDo(context, () => ref.read(announcementsProvider.notifier).withdraw(item.id))) {
      Haptics.land();
      showToast(context, 'Withdrawn. Nobody sees the banner now.');
    } else {
      setState(() => _leaving.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(announcementsProvider);
    final showing = [
      for (final item in all)
        if (item.active || _leaving.contains(item.id)) item,
    ];
    final earlier = [
      for (final item in all)
        if (!item.active && !_leaving.contains(item.id)) item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showing.isEmpty)
          EmptyState(
            title: 'No banner is up',
            message:
                'People’s homes start with their own trek, which is how it should be on most days.',
            action: 'Write one',
            onAction: widget.onWrite,
          ),
        for (final item in showing)
          _Showing(
            item,
            key: ValueKey(item.id),
            leaving: _leaving.contains(item.id),
            onWithdraw: () => _withdraw(item),
            onGone: () => setState(() => _leaving.remove(item.id)),
          ),
        if (showing.isNotEmpty)
          Text(
            'Withdrawing takes the banner down. The same words stay in people’s notices.',
            style: Type.small.soft(context),
          ),
        if (earlier.isNotEmpty) ...[
          const SectionTitle('Withdrawn'),
          RowGroup(
            children: [
              for (final item in earlier)
                TrailRow(
                  title: item.title,
                  detail:
                      'To ${audienceWords(item.audience)}, ${Format.day(item.at)}. Tap to use it again',
                  trailing: const Icon(Icons.edit_outlined, size: 21),
                  onTap: () => widget.onUseAgain(item),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Showing extends ConsumerStatefulWidget {
  const _Showing(
    this.item, {
    required this.leaving,
    required this.onWithdraw,
    required this.onGone,
    super.key,
  });

  final Announcement item;
  final bool leaving;
  final VoidCallback onWithdraw;
  final VoidCallback onGone;

  @override
  ConsumerState<_Showing> createState() => _ShowingState();
}

class _ShowingState extends ConsumerState<_Showing> with SingleTickerProviderStateMixin {
  late final _out = AnimationController(vsync: this, duration: const Duration(milliseconds: 820))
    ..addStatusListener((status) {
      if (status.isCompleted) widget.onGone();
    });
  late final _foot = ReverseAnimation(CurvedAnimation(parent: _out, curve: const Interval(0, .25)));

  @override
  void didUpdateWidget(_Showing old) {
    super.didUpdateWidget(old);
    if (old.leaving || !widget.leaving) return;
    if (Motion.reduced(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onGone();
      });
    } else {
      _out.forward();
    }
  }

  @override
  void dispose() {
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return IgnorePointer(
      ignoring: widget.leaving,
      child: Folding(
        t: _out,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnnouncementCard(item),
            FadeTransition(
              opacity: _foot,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 0, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'To ${audienceWords(item.audience)}, ${Format.ago(item.at, ref.watch(clockProvider)())}',
                        style: Type.small.soft(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    QuietButton(label: 'Withdraw', onPressed: widget.onWithdraw),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
