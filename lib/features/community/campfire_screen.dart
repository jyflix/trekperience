import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../data/weather/sun_times.dart' show moonPhaseAt;
import '../../domain/domain.dart';
import 'campfire_doors.dart';
import 'fire.dart';
import 'fire_header.dart';
import 'just_shared.dart';
import 'post_card.dart';
import 'spark_flight.dart';
import 'voice.dart';

/// Where people tell the next group what the trail is like. The fire at the
/// top burns as high as the week was talkative, and the page under it is what
/// was said.
class CampfireScreen extends ConsumerStatefulWidget {
  const CampfireScreen({super.key});

  @override
  ConsumerState<CampfireScreen> createState() => _CampfireScreenState();
}

class _CampfireScreenState extends ConsumerState<CampfireScreen>
    with SingleTickerProviderStateMixin {
  final _fire = Fire();
  final _scroll = ScrollController();

  /// Brings a new post in: the spark flies for the first half and its card
  /// opens in the second.
  late final _arrival = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
    value: 1,
  );
  String? _newest;
  PostKind? _only;
  DateTime? _refreshed;
  bool _ready = true;

  static const _enough = 96.0;

  @override
  void initState() {
    super.initState();
    _arrival.addListener(_land);
    ref.listenManual(justSharedProvider, (_, id) {
      if (id != null) scheduleMicrotask(() => _welcome(id));
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _arrival.dispose();
    _scroll.dispose();
    _fire.dispose();
    super.dispose();
  }

  void _welcome(String id) {
    if (!mounted) return;
    ref.read(justSharedProvider.notifier).landed();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _only = null;
      _newest = id;
      _landed = false;
    });
    Motion.reduced(context) ? _arrival.value = 1 : _arrival.forward(from: 0);
  }

  bool _landed = true;

  void _land() {
    if (_landed || _arrival.value < SparkFlight.lands) return;
    _landed = true;
    _fire.leap();
    Haptics.strike();
  }

  /// Pulling the page down is leaning in to blow on the fire.
  bool _pulled(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final by = n.metrics.minScrollExtent - n.metrics.pixels;
    _fire.breath = clamp01(by / _enough);
    if (by < 20) _ready = true;
    final held = n is ScrollUpdateNotification && n.dragDetails != null;
    if (by >= _enough && held && _ready) _blow();
    return false;
  }

  void _blow() {
    _ready = false;
    Haptics.land();
    if (!Motion.reduced(context)) _fire.leap();
    ref.read(todayProvider.notifier).refresh();
    setState(() => _refreshed = ref.read(clockProvider)());
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final feed = ref.watch(feedProvider);
    final open = ref.watch(flagsProvider.select((flags) => flags.campfireOpen));
    final week = sharedThisWeek(feed, now);
    final shown = [
      for (final post in feed)
        if (_only == null || post.kind == _only) post,
    ];
    return Stack(
      children: [
        ScrollConfiguration(
          behavior: const _Springy(),
          child: NotificationListener<ScrollNotification>(
            onNotification: _pulled,
            child: TabPage(
              controller: _scroll,
              header: FireHeader(
                fire: _fire,
                size: open ? fireSize(week) : embers,
                caps: open ? _around(feed, now) : const [],
                detail: switch (_refreshed) {
                  _ when !open => 'Closed for now',
                  final at? => 'Up to date at ${Format.time(at)}',
                  _ when week == 0 => 'Nothing shared this week yet',
                  _ => '${Format.plural(week, 'post')} this week',
                },
                moonPhase: moonPhaseAt(now),
                onBlow: _blow,
                action: ref.watch(voiceProvider) == Voice.open
                    ? RoundAction(
                        icon: Icons.edit_rounded,
                        label: 'Share something',
                        onScene: true,
                        onPressed: () => context.push(Routes.compose),
                      )
                    : null,
              ),
              slivers: [
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(Space.gutter, 10, Space.gutter, 0),
                    child: CampfireDoors(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _Filters(picked: _only, onPick: (kind) => setState(() => _only = kind)),
                ),
                if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(padding: Space.page, child: NothingHere(_only)),
                  )
                else
                  SliverPadding(
                    key: ValueKey(_only),
                    padding: Space.page,
                    sliver: SliverList.builder(
                      itemCount: shown.length + 1,
                      itemBuilder: (context, i) {
                        if (i == shown.length) return const _LastEmber();
                        final post = shown[i];
                        final card = Padding(
                          key: ValueKey(post.id),
                          padding: const EdgeInsets.only(bottom: 34),
                          child: PostCard(post),
                        );
                        if (post.id == _newest) return NewArrival(_arrival, child: card);
                        return i < 3 ? Ascend(key: card.key, order: i, child: card) : card;
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: SparkFlight(
              _arrival,
              to: FireHeader.heart(MediaQuery.sizeOf(context), MediaQuery.paddingOf(context).top),
            ),
          ),
        ),
      ],
    );
  }

  /// The caps of whoever wrote something this week, latest first.
  List<Role> _around(List<Post> feed, DateTime now) {
    final users = {for (final user in ref.watch(usersProvider)) user.id: user.role};
    final people = <String>{
      for (final post in feed)
        if (now.difference(post.at) < const Duration(days: 7)) post.authorId,
    };
    return [for (final id in people.take(8)) users[id] ?? Role.explorer];
  }
}

/// Pages on Android do not give when pulled. This one has to.
class _Springy extends ScrollBehavior {
  const _Springy();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}

class _Filters extends StatelessWidget {
  const _Filters({required this.picked, required this.onPick});

  final PostKind? picked;
  final ValueChanged<PostKind?> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(Space.gutter, 26, Space.gutter, 24),
    child: Row(
      children: [
        for (final (kind, label) in const [
          (null, 'All'),
          (PostKind.story, 'Stories'),
          (PostKind.question, 'Questions'),
          (PostKind.buddy, 'Buddy plans'),
        ]) ...[
          PickChip(label: label, picked: kind == picked, onTap: () => onPick(kind)),
          const SizedBox(width: 8),
        ],
      ],
    ),
  );
}

/// The end of the feed.
class _LastEmber extends StatelessWidget {
  const _LastEmber();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 20),
    child: Column(
      children: [
        Icon(Icons.local_fire_department_rounded, size: 22, color: context.palette.inkFaint),
        const SizedBox(height: 6),
        Text('That is everything so far.', style: Type.small.soft(context)),
      ],
    ),
  );
}
