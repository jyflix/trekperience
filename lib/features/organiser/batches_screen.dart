import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'batch_seed.dart';
import 'batch_sheet.dart';
import 'board_focus.dart';
import 'departure_row.dart';
import 'departures.dart';
import 'season_board.dart';
import 'season_rows.dart';
import 'stop_note.dart';

/// The season board, and under it whatever it has been set to: a week, or all
/// the dates of one trek.
class BatchesScreen extends ConsumerStatefulWidget {
  const BatchesScreen({super.key});

  @override
  ConsumerState<BatchesScreen> createState() => _BatchesScreenState();
}

class _BatchesScreenState extends ConsumerState<BatchesScreen> {
  final _board = GlobalKey<SeasonBoardState>();

  /// Where another screen wants the board to go when it opens.
  late final DateTime? _arriveAt = ref.read(boardFocusProvider);
  late DateTime? _monday = _arriveAt == null ? null : mondayOf(_arriveAt);
  String? _trekId;

  @override
  void initState() {
    super.initState();
    if (_arriveAt != null) _focusUsed();
  }

  /// A wish is granted once.
  void _focusUsed() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) ref.read(boardFocusProvider.notifier).show(null);
  });

  void _newBatch({String? trekId, DateTime? around}) {
    ref.read(batchSeedProvider.notifier).plant(trekId: trekId, around: around);
    context.push(Routes.newBatch);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(boardFocusProvider, (_, day) {
      if (day == null) return;
      setState(() => _trekId = null);
      _board.currentState?.travelTo(day);
      _focusUsed();
    });
    final all = ref.watch(departuresProvider);
    final today = ref.watch(todayProvider);
    final monday = _monday ?? mondayOf(today);
    final trek = all.where((d) => d.trek.id == _trekId).firstOrNull?.trek;
    final leaderless = ref.watch(leaderlessProvider).length;
    return TabPage(
      title: 'Batches',
      actions: [
        if (all.isNotEmpty)
          RoundAction(icon: Icons.add_rounded, label: 'New batch', onPressed: _newBatch),
      ],
      slivers: [
        if (all.isNotEmpty) ...[
          SliverPadding(
            padding: Space.pageOf(context),
            sliver: SliverList.list(
              children: [
                for (final it in ref.watch(stoppedSalesProvider))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: StopNote(title: it.stop.title(it.trek), detail: it.inWords),
                  ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: SeasonBoard(
              key: _board,
              departures: all,
              today: today,
              arriveAt: _arriveAt,
              trekId: trek?.id,
              onWeek: (week) => setState(() => _monday = week),
              onTrek: (id) => setState(() => _trekId = id),
              onOpen: (d) => showBatch(context, d.batch.id),
            ),
          ),
          SliverPadding(
            padding: Space.pageOf(context),
            sliver: SliverList.list(
              children: [
                const SizedBox(height: 6),
                const _Legend(),
                if (trek == null) ..._week(all, monday, today) else ..._oneTrek(all, trek, today),
                if (leaderless > 0) ...[
                  const SizedBox(height: 22),
                  RowGroup(
                    children: [
                      TrailRow(
                        icon: Icons.person_search_outlined,
                        title:
                            '${Format.plural(leaderless, 'batch has', 'batches have')} no leader',
                        detail: 'See who is free',
                        onTap: () => context.push(Routes.assign),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
      children: [
        if (all.isEmpty)
          EmptyState(
            scene: Role.organiser.scene,
            title: 'No batches yet',
            message: 'Pick a trek and a date, and people can book it at once.',
            action: 'Open a batch',
            onAction: _newBatch,
          ),
      ],
    );
  }

  List<Widget> _week(List<Departure> all, DateTime monday, DateTime today) {
    final sunday = monday.plusDays(6);
    final weeks = mondayOf(today).daysUntil(monday) ~/ 7;
    final range = Format.range(monday, sunday);
    final inIt = [
      for (final d in all)
        if (d.batch.start.daysUntil(sunday) >= 0 && monday.daysUntil(d.batch.end) >= 0) d,
    ];
    final relative = switch (weeks) {
      0 => 'This week',
      1 => 'Next week',
      -1 => 'Last week',
      _ => null,
    };
    return [
      SectionTitle(relative ?? range, padding: const EdgeInsets.only(top: 24, bottom: 2)),
      if (relative != null) Text(range, style: Type.small.soft(context)),
      const SizedBox(height: 4),
      if (inIt.isEmpty)
        ..._emptyWeek(all, monday, today)
      else
        ..._rows(inIt, of: monday, byDate: false),
    ];
  }

  List<Widget> _emptyWeek(List<Departure> all, DateTime monday, DateTime today) {
    final sunday = monday.plusDays(6);
    final past = today.daysUntil(sunday) < 1;
    final next = all
        .where((d) => d.isAhead && sunday.daysUntil(d.batch.start) > 0)
        .fold<Departure?>(
          null,
          (best, d) => best == null || d.batch.start.isBefore(best.batch.start) ? d : best,
        );
    final what = past ? 'Nobody was out.' : 'Nothing leaves and nobody is out.';
    return [
      const SizedBox(height: 6),
      Text(
        next == null
            ? '$what No batch after it either.'
            : '$what Next is ${next.trek.name} on ${Format.day(next.batch.start)}.',
        style: Type.body.soft(context),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          if (!past)
            QuietButton(
              label: 'New batch this week',
              icon: Icons.add_rounded,
              onPressed: () => _newBatch(around: monday),
            ),
          if (next != null)
            QuietButton(
              label: 'Go to ${Format.range(next.batch.start, next.batch.start)}',
              onPressed: () => _board.currentState?.travelTo(next.batch.start),
            ),
        ],
      ),
    ];
  }

  List<Widget> _oneTrek(List<Departure> all, Trek trek, DateTime today) {
    final own = all.where((d) => d.trek.id == trek.id);
    final now = [
      for (final d in own)
        if (!d.batch.isOver) d,
    ];
    final past = [
      for (final d in own)
        if (d.batch.isOver) d,
    ];
    return [
      SectionTitle(
        trek.name,
        action: 'Show all treks',
        onAction: () => setState(() => _trekId = null),
        padding: const EdgeInsets.only(top: 24, bottom: 4),
      ),
      if (now.isEmpty) Text('No dates are open.', style: Type.body.soft(context)),
      ..._rows(now, of: trek.id, byDate: true),
      if (!trek.isClosed && trek.status == TrekStatus.live) ...[
        const SizedBox(height: 10),
        QuietButton(
          label: 'New batch on ${trek.name}',
          icon: Icons.add_rounded,
          expand: true,
          onPressed: () => _newBatch(trekId: trek.id),
        ),
      ],
      if (past.isNotEmpty) ...[
        const SectionTitle('Over', padding: EdgeInsets.only(top: 26, bottom: 2)),
        ..._rows(past.reversed.toList(), of: trek.id, byDate: true),
      ],
    ];
  }

  /// [of] names the list, so that another week comes in as something new.
  List<Widget> _rows(List<Departure> departures, {required Object of, required bool byDate}) => [
    for (final (i, d) in departures.indexed) ...[
      if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
      Ascend(
        key: ValueKey((of, d.batch.id)),
        order: i,
        rise: 12,
        child: DepartureRow(
          departure: d,
          byDate: byDate,
          seed: i + 4,
          onTap: () => showBatch(context, d.batch.id),
        ),
      ),
    ],
  ];
}

/// What the colours on the board stand for.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    Widget entry(Widget mark, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: Type.caption.soft(context))),
      ],
    );
    Widget swatch(Color color, {Color? edge}) => Container(
      width: 16,
      height: 11,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        border: edge == null ? null : Border.all(color: edge, width: 1.4),
      ),
    );
    return ExcludeSemantics(
      child: Wrap(
        spacing: 16,
        runSpacing: 6,
        children: [
          entry(swatch(Role.organiser.cap), 'Sold'),
          entry(swatch(c.sunWash, edge: c.sun.withValues(alpha: .5)), 'Good months'),
          entry(CustomPaint(size: const Size(16, 11), painter: _HatchSwatch(c)), 'Avoid'),
          entry(Icon(Icons.error_rounded, size: 15, color: c.warn), 'No leader'),
        ],
      ),
    );
  }
}

class _HatchSwatch extends CustomPainter {
  _HatchSwatch(this.c);

  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)))
      ..drawColor(c.sunken, BlendMode.src);
    final pen = Paint()
      ..color = c.inkFaint.withValues(alpha: .6)
      ..strokeWidth = 1;
    for (var x = -size.height; x < size.width; x += 4) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), pen);
    }
  }

  @override
  bool shouldRepaint(_HatchSwatch old) => old.c != c;
}
