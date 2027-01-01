import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'explore_bar.dart';
import 'filter_sheet.dart';
import 'trek_filter.dart';
import 'trek_stage.dart';
import 'trek_status.dart';
import 'way_out.dart';

/// Every trek there is, by name, by month or by what someone can manage, as
/// stones along a road or as pins on the map.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _typed = TextEditingController();
  TrekQuery _query = const TrekQuery();
  TrekSort _sort = TrekSort.season;
  bool _onMap = false;

  void _ask(TrekQuery query) {
    if (query.text != _typed.text) _typed.text = query.text;
    setState(() => _query = query);
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final treks = ref.watch(liveTreksProvider);
    final me = ref.watch(currentUserProvider);
    final today = ref.watch(todayProvider);
    final desk = trekDesk(ref, me);
    final found = findTreks(treks, _query, desk, sort: _sort, thisMonth: today.month);
    return Scaffold(
      body: Column(
        children: [
          ExploreBar(
            controller: _typed,
            query: _query,
            thisMonth: today.month,
            onQuery: _ask,
            onFilters: () => _openFilters(treks, desk, today.month),
          ),
          Expanded(
            child: TrekStage(
              treks: found,
              month: _query.month ?? today.month,
              onMap: _onMap,
              onToggle: () {
                FocusScope.of(context).unfocus();
                setState(() => _onMap = !_onMap);
              },
              heading: _Heading(
                count: found.length,
                sort: _sort,
                knowsMe: me?.toldFitness ?? false,
                onSort: _pickSort,
              ),
              arms: [
                (
                  label: 'Season dial',
                  icon: Icons.wb_sunny_outlined,
                  onTap: () => context.push(Routes.season),
                ),
                (
                  label: 'Long weekends',
                  icon: Icons.event_available_outlined,
                  onTap: () => context.push(Routes.longWeekends),
                ),
                (
                  label: 'Which suits me',
                  icon: Icons.alt_route_rounded,
                  onTap: () => context.push(Routes.match),
                ),
                (
                  label: 'Compare two',
                  icon: Icons.compare_rounded,
                  onTap: () => context.push('/compare'),
                ),
              ],
              wayOut: found.isEmpty
                  ? wayOut(ref, treks: treks, query: _query, desk: desk, onQuery: _ask)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilters(List<Trek> treks, TrekDesk desk, int thisMonth) async {
    FocusScope.of(context).unfocus();
    final picked = await askFilters(
      context,
      query: _query,
      thisMonth: thisMonth,
      countOf: (query) => treks.where((trek) => matches(trek, query, desk)).length,
    );
    if (picked != null && mounted) _ask(picked);
  }

  Future<void> _pickSort() async {
    final knowsMe = ref.read(currentUserProvider)?.toldFitness ?? false;
    final picked = await showTrailSheet<TrekSort>(
      context,
      title: 'In which order',
      builder: (context) => Column(
        children: [
          for (final sort in TrekSort.values)
            TrailRow(
              title: sortLabel(sort, knowsMe: knowsMe),
              detail: switch (sort) {
                TrekSort.fits when knowsMe => 'By how ready you are for each one',
                TrekSort.fits => 'Tell us how fit you are, and this becomes what fits you',
                _ => null,
              },
              trailing: sort == _sort
                  ? Icon(Icons.check_rounded, color: context.palette.sunInk)
                  : const SizedBox.shrink(),
              onTap: () => Navigator.of(context).pop(sort),
            ),
        ],
      ),
    );
    if (picked != null && mounted) setState(() => _sort = picked);
  }
}

/// "Fits me best" means nothing until someone has told us about themselves;
/// until then the same score only says which treks are gentle.
String sortLabel(TrekSort sort, {required bool knowsMe}) =>
    sort == TrekSort.fits && !knowsMe ? 'Gentlest first' : sort.label;

/// How many there are, and in which order.
class _Heading extends StatelessWidget {
  const _Heading({
    required this.count,
    required this.sort,
    required this.knowsMe,
    required this.onSort,
  });

  final int count;
  final TrekSort sort;
  final bool knowsMe;
  final VoidCallback onSort;

  @override
  Widget build(BuildContext context) {
    // The empty state says it better than "0 treks".
    if (count == 0) return const SizedBox(height: 4);
    final c = context.palette;
    final label = sortLabel(sort, knowsMe: knowsMe);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            label: Format.plural(count, 'trek'),
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RollingNumber(
                count,
                style: Type.display
                    .ink(context)
                    .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                suffix: count == 1 ? ' trek' : ' treks',
              ),
            ),
          ),
          if (count > 1)
            Pressable(
              onTap: onSort,
              label: 'Order: $label. Change',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text(label, style: Type.smallStrong.soft(context))),
                    const SizedBox(width: 4),
                    Icon(Icons.expand_more_rounded, size: 19, color: c.inkSoft),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
