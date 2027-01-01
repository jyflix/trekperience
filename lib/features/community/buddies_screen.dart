import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'plan_ticket.dart';
import 'plans.dart';
import 'post_menu.dart';
import 'ticket.dart';
import 'voice.dart';
import 'way_filter.dart';

/// Who is going my way: seats people offer on the road to a trek, by day.
class BuddiesScreen extends ConsumerStatefulWidget {
  const BuddiesScreen({super.key});

  @override
  ConsumerState<BuddiesScreen> createState() => _BuddiesScreenState();
}

class _BuddiesScreenState extends ConsumerState<BuddiesScreen> {
  Way _way = const Way();

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final all = upcomingPlans(ref.watch(feedProvider), now);
    final shown = all.where(_way.leadsTo).toList();
    final voice = ref.watch(voiceProvider);
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                const TrailBar(title: 'Who is going my way?'),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text('Who is going my way?', style: Type.display.ink(context)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Free seats on the way to a trek. You settle the rest in the '
                          'comments, and nobody sees your number.',
                          style: Type.body.soft(context),
                        ),
                        if (voice == Voice.closed) ...[
                          const SizedBox(height: 14),
                          const Tag(
                            'The campfire is closed for now, so nobody can join',
                            tone: Tone.warn,
                            icon: Icons.nights_stay_rounded,
                          ),
                        ],
                        if (all.isNotEmpty)
                          WayFilter(
                            way: _way,
                            plans: all,
                            onChanged: (way) => setState(() => _way = way),
                          ),
                      ],
                    ),
                  ),
                ),
                if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: Space.page,
                      child: _NobodyGoes(
                        _way,
                        others: all.isNotEmpty,
                        onShowAll: () => setState(() => _way = const Way()),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    key: ValueKey(_way),
                    padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 36),
                    sliver: SliverList.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final post = shown[i];
                        final date = post.buddy!.date;
                        final row = Column(
                          key: ValueKey(post.id),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (i == 0 || !date.isSameDay(shown[i - 1].buddy!.date))
                              _Day(date, today: now)
                            else
                              const SizedBox(height: 18),
                            RideTicket(
                              post,
                              open: () => context.push(Routes.post(post.id)),
                              hold: () {
                                Haptics.land();
                                showPostMenu(context, ref, post);
                              },
                            ),
                          ],
                        );
                        return i < 2 ? Ascend(key: row.key, order: i, child: row) : row;
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (voice != Voice.closed)
            BottomDock(
              child: SunButton(
                label: 'Start your own plan',
                onPressed: () {
                  if (mayAdd(context, ref)) context.push(_way.compose);
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// The day everything below it leaves.
class _Day extends StatelessWidget {
  const _Day(this.date, {required this.today});

  final DateTime date;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 30, bottom: 13),
    child: Semantics(
      header: true,
      child: Wrap(
        spacing: 11,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          Text(Format.day(date), style: Type.title.ink(context)),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(untilWords(today.daysUntil(date)), style: Type.body.soft(context)),
          ),
        ],
      ),
    ),
  );
}

class _NobodyGoes extends ConsumerWidget {
  const _NobodyGoes(this.way, {required this.others, required this.onShowAll});

  final Way way;

  /// Whether there are plans for other ways.
  final bool others;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = way.trekId == null ? null : ref.watch(trekByIdProvider(way.trekId!));
    return Column(
      children: [
        EmptyState(
          title: others ? 'Nobody is going that way yet' : 'Nobody has a plan right now',
          message: others
              ? 'Start your own plan, and the next person who looks for '
                    '${trek?.name ?? way.from} finds you.'
              : 'If you are leaving soon, say from where and when. Others can take a seat.',
          scene: trek?.scene ?? EmptyState.quiet,
        ),
        if (others) QuietButton(label: 'Show every plan', onPressed: onShowAll),
        const SizedBox(height: 24),
      ],
    );
  }
}
