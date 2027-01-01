import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/role_scene.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'desk_entries.dart';
import 'desk_filter.dart';
import 'desk_prep.dart';
import 'desk_ticket.dart';

/// The bookings desk: every ticket sold, newest on top, and what each batch
/// needs on its first morning.
class BookingsDeskScreen extends ConsumerStatefulWidget {
  const BookingsDeskScreen({super.key});

  @override
  ConsumerState<BookingsDeskScreen> createState() => _BookingsDeskScreenState();
}

class _BookingsDeskScreenState extends ConsumerState<BookingsDeskScreen> {
  final _query = TextEditingController();

  /// The one ticket that is folded open.
  String? _openId;

  DeskFilterNotifier get _filter => ref.read(deskFilterProvider.notifier);

  @override
  void initState() {
    super.initState();
    _query.text = ref.read(deskFilterProvider).query;
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A batch may send its organiser here with a filter of its own.
    ref.listen(deskFilterProvider.select((filter) => filter.query), (_, query) {
      if (query != _query.text) _query.text = query;
    });
    final entries = ref.watch(deskEntriesProvider);
    final filter = ref.watch(deskFilterProvider);
    final now = ref.watch(clockProvider)();
    final batch = filter.batchId == null ? null : ref.watch(departureProvider(filter.batchId!));
    final shown = filter.of(entries);

    if (entries.isEmpty) {
      return TabPage(
        title: 'Bookings',
        children: [_Nothing(hasBatches: _hasBatches)],
      );
    }
    return TabPage(
      title: 'Bookings',
      slivers: [
        SliverPadding(
          padding: Space.page,
          sliver: SliverToBoxAdapter(
            child: _Search(controller: _query, onChanged: _filter.search),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _Chips(
              entries: entries,
              filter: filter,
              batch: batch,
              onBatch: () => _chooseBatch(entries),
              onState: _filter.showState,
            ),
          ),
        ),
        SliverPadding(
          padding: Space.page,
          sliver: SliverToBoxAdapter(child: _ready(entries, filter, batch, now)),
        ),
        if (shown.isEmpty)
          SliverPadding(
            padding: Space.page,
            sliver: SliverToBoxAdapter(
              child: _NoMatch(query: filter.query.trim(), batch: batch, onClear: _filter.clear),
            ),
          )
        else
          SliverPadding(
            padding: Space.page,
            sliver: SliverList.builder(
              itemCount: shown.length,
              findChildIndexCallback: (key) {
                final at = shown.indexWhere((e) => ValueKey(e.booking.id) == key);
                return at < 0 ? null : at;
              },
              itemBuilder: (context, i) => _ticket(shown, i, now, showTrek: batch == null),
            ),
          ),
      ],
    );
  }

  bool get _hasBatches => ref.watch(departuresProvider).isNotEmpty;

  Widget _ticket(List<DeskEntry> shown, int i, DateTime now, {required bool showTrek}) {
    final entry = shown[i], id = entry.booking.id;
    final when = bookedWhen(entry.booking.createdAt, now);
    final before = i == 0 ? null : bookedWhen(shown[i - 1].booking.createdAt, now);
    final ticket = DeskTicket(
      entry: entry,
      now: now,
      showTrek: showTrek,
      open: _openId == id,
      onTap: () => setState(() => _openId = _openId == id ? null : id),
    );
    return Column(
      key: ValueKey(id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (when != before)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 20 : 14, bottom: 9),
            child: Semantics(header: true, child: Text(when, style: Type.heading.ink(context))),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          // What comes in by scrolling is simply there.
          child: i < 6 ? Ascend(order: i, rise: 14, child: ticket) : ticket,
        ),
      ],
    );
  }

  /// For one batch the whole list of what to bring, otherwise a pointer to the
  /// next batch that needs something.
  Widget _ready(List<DeskEntry> entries, DeskFilter filter, Departure? batch, DateTime now) {
    Prep prepFor(Departure d) => Prep.of([
      for (final entry in entries)
        if (entry.booking.batchId == d.batch.id) entry.booking,
    ]);
    if (batch != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: PrepList(batch, prep: prepFor(batch)),
      );
    }
    if (!filter.isEmpty) return const SizedBox.shrink();
    final next = ref
        .watch(departuresProvider)
        .where((d) => d.isAhead && d.heads > 0 && now.daysUntil(d.batch.start) >= 0)
        .firstOrNull;
    if (next == null) return const SizedBox.shrink();
    final prep = prepFor(next);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: RowGroup(
        children: [
          TrailRow(
            icon: Icons.inventory_2_outlined,
            title:
                'Get ready for ${next.trek.name}, '
                '${whenInWords(now.daysUntil(next.batch.start))}',
            detail: prep.isNothing
                ? '${Format.plural(prep.people, 'person', 'people')}, no extras'
                : prep.inWords,
            onTap: () => _filter.only(next.batch.id),
          ),
        ],
      ),
    );
  }

  Future<void> _chooseBatch(List<DeskEntry> entries) async {
    FocusScope.of(context).unfocus();
    final counts = <String, int>{};
    for (final entry in entries) {
      counts[entry.booking.batchId] = (counts[entry.booking.batchId] ?? 0) + 1;
    }
    final all = [
      for (final d in ref.read(departuresProvider))
        if (counts.containsKey(d.batch.id)) d,
    ];
    final live = [
      for (final d in all)
        if (!d.batch.isOver) d,
    ];
    final over = [
      for (final d in all.reversed)
        if (d.batch.isOver) d,
    ];
    final picked = await showTrailSheet<({String? id})>(
      context,
      title: 'Which batch?',
      tall: true,
      builder: (sheet) {
        Widget row(Departure d) => TrailRow(
          title: d.trek.name,
          detail: '${d.dates}, ${Format.plural(counts[d.batch.id]!, 'booking')}',
          onTap: () => Navigator.of(sheet).pop((id: d.batch.id)),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrailRow(
              title: 'All batches',
              detail: Format.plural(entries.length, 'booking'),
              onTap: () => Navigator.of(sheet).pop((id: null)),
            ),
            for (final d in live) row(d),
            if (over.isNotEmpty)
              const SectionTitle('Over', padding: EdgeInsets.only(top: 18, bottom: 2)),
            for (final d in over) row(d),
          ],
        );
      },
    );
    if (picked != null && mounted) _filter.showBatch(picked.id);
  }
}

class _Search extends StatelessWidget {
  const _Search({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => TextField(
      controller: controller,
      onChanged: onChanged,
      style: Type.body.ink(context),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      decoration: InputDecoration(
        hintText: 'Name or code',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Clear the search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
      ),
    ),
  );
}

/// Which batch, then how the bookings stand. Only what there is some of.
class _Chips extends StatelessWidget {
  const _Chips({
    required this.entries,
    required this.filter,
    required this.batch,
    required this.onBatch,
    required this.onState,
  });

  final List<DeskEntry> entries;
  final DeskFilter filter;
  final Departure? batch;
  final VoidCallback onBatch;
  final ValueChanged<DeskState> onState;

  @override
  Widget build(BuildContext context) {
    final here = DeskFilter(query: filter.query, batchId: filter.batchId).of(entries);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: Space.page,
      child: Row(
        children: [
          PickChip(
            icon: Icons.calendar_month_outlined,
            label: batch == null
                ? 'All batches'
                : '${batch!.trek.name}, ${Format.range(batch!.batch.start, batch!.batch.start)}',
            picked: batch != null,
            onTap: onBatch,
          ),
          Container(
            width: 1,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: context.palette.line,
          ),
          for (final state in DeskState.values)
            if (here.where(state.fits).length case final count
                when count > 0 || state == filter.state || state == DeskState.all)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: PickChip(
                  label: '${state.label} $count',
                  picked: state == filter.state,
                  onTap: () {
                    Haptics.tick();
                    onState(state);
                  },
                ),
              ),
        ],
      ),
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.query, required this.batch, required this.onClear});

  final String query;
  final Departure? batch;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          query.isEmpty ? 'No bookings like that' : 'Nobody called “$query”',
          style: Type.title.ink(context),
        ),
        const SizedBox(height: 6),
        Text(
          [
            if (query.isNotEmpty) 'No name or code matches.',
            if (batch != null) 'Only ${batch!.trek.name}, ${batch!.dates}, is being looked at.',
            if (query.isEmpty && batch == null) 'Look at all of them instead.',
          ].join(' '),
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 16),
        QuietButton(label: 'Show all bookings', onPressed: onClear),
      ],
    ),
  );
}

/// Nobody has ever booked.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.hasBatches});

  final bool hasBatches;

  @override
  Widget build(BuildContext context) => EmptyState(
    scene: Role.organiser.scene,
    title: 'No bookings yet',
    message: hasBatches
        ? 'Each one lands here the moment somebody pays. Share a date to get the first.'
        : 'Each one lands here the moment somebody pays. First they need a date to book.',
    action: hasBatches ? 'See your batches' : 'Open a batch',
    onAction: () => hasBatches ? context.go(Routes.batches) : context.push(Routes.newBatch),
  );
}
