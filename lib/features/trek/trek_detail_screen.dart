import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/open_route.dart';
import '../../common/trek_stone.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/models/trek.dart';
import 'before_you_go.dart';
import 'can_i_go.dart';
import 'dates_section.dart';
import 'reviews_section.dart';
import 'sky_bar.dart';
import 'story_section.dart';
import 'sun_clock.dart';
import 'sun_time.dart';
import 'trail_reports_section.dart';
import 'trek_actions.dart';
import 'trek_dock.dart';
import 'trek_intro.dart';
import 'up_there.dart';
import 'walk_plan.dart';
import 'walk_reader.dart';
import 'walk_section.dart';

/// One trek, told well enough to decide.
class TrekDetailScreen extends ConsumerWidget {
  const TrekDetailScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    return trek == null ? const NoSuchTrek() : _TrekPage(key: ValueKey(trekId), trek: trek);
  }
}

/// For a link to a trek that is not in the catalogue, or no longer.
class NoSuchTrek extends StatelessWidget {
  const NoSuchTrek({super.key});

  @override
  Widget build(BuildContext context) => TrailPage(
    title: '',
    children: [
      EmptyState(
        title: 'This trek is not here',
        message: 'The link may be old, or the trek has been taken down.',
        action: 'See all treks',
        onAction: () => openRoute(context, Routes.explore),
      ),
    ],
  );
}

class _TrekPage extends ConsumerStatefulWidget {
  const _TrekPage({required this.trek, super.key});

  final Trek trek;

  @override
  ConsumerState<_TrekPage> createState() => _TrekPageState();
}

class _TrekPageState extends ConsumerState<_TrekPage> with TickerProviderStateMixin {
  final _scroll = ScrollController();
  late final SunTime _time;
  late WalkReader _walk;

  @override
  void initState() {
    super.initState();
    final clock = ref.read(clockProvider);
    _time = SunTime(
      vsync: this,
      day: SunClock.of(widget.trek, clock()),
      now: () => SunClock.hourOf(clock()),
    );
    _walk = _reader();
  }

  WalkReader _reader() => WalkReader(plan: WalkPlan.of(widget.trek), scroll: _scroll);

  @override
  void didUpdateWidget(_TrekPage old) {
    super.didUpdateWidget(old);
    // A new review changes the trek, but not the walk.
    if (old.trek.itinerary == widget.trek.itinerary &&
        old.trek.waypoints == widget.trek.waypoints) {
      return;
    }
    _walk.dispose();
    _walk = _reader();
  }

  @override
  void dispose() {
    _time.dispose();
    _walk.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final today = ref.watch(todayProvider);
    final screen = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      bottomNavigationBar: TrekDock(trek: trek),
      body: LayoutBuilder(
        builder: (context, box) {
          _walk.layOut(
            bar: SkyBar.folded + top,
            strip: (screen.height * .21).clamp(146.0, 184.0),
            page: box.maxHeight,
          );
          return CustomScrollView(
            controller: _scroll,
            slivers: [
              SkyBar(
                trek: trek,
                time: _time,
                moonPhase: moonPhaseAt(today),
                height: (screen.height * .58).clamp(330.0, 560.0),
                below: _walk.sky,
                actions: [
                  SaveButton(trekId: trek.id),
                  ShareAction(trek: trek),
                  CompareAction(trek: trek),
                ],
              ),
              SliverToBoxAdapter(child: TrekIntro(trek: trek)),
              SliverToBoxAdapter(
                child: CanIGo(trek: trek, month: today.month),
              ),
              SliverToBoxAdapter(child: StorySection(trek: trek)),
              if (_walk.plan.isDrawable) ...[
                SliverToBoxAdapter(
                  child: _WalkTitle(trek: trek, plan: _walk.plan),
                ),
                WalkSection(reader: _walk, scene: trek.scene),
              ],
              // Built as they come near: nobody has to wait for the reviews to
              // see the mountain.
              SliverList.list(
                children: [
                  LookOutFor(trek: trek),
                  UpThere(trek: trek),
                  TrailReportsSection(trek: trek),
                  // Nobody picks a date before they know what it is like.
                  DatesSection(trek: trek),
                  BeforeYouGo(trek: trek),
                  Sources(trek: trek),
                  ReviewsSection(trek: trek),
                  const SizedBox(height: 30),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WalkTitle extends StatelessWidget {
  const _WalkTitle({required this.trek, required this.plan});

  final Trek trek;
  final WalkPlan plan;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'The walk',
          padding: const EdgeInsets.only(top: 38, bottom: 4),
          action: 'Route map',
          onAction: () => context.push(Routes.route(trek.id)),
        ),
        Text(_sum, style: Type.body.soft(context)),
        const SizedBox(height: 10),
      ],
    ),
  );

  String get _sum {
    final days = plan.days.where((day) => day.isOnFoot).length;
    final hours = Format.plural((plan.hoursOnFoot.inMinutes / 60).round(), 'hour');
    return days == 1
        ? 'One day of walking, about $hours.'
        : '$days days of walking, about $hours in all.';
  }
}
