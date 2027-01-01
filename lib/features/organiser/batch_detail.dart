import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../common/access_note.dart' show checkedDay;
import '../../common/attempt.dart';
import '../../common/outside.dart';
import '../../common/samples.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/glide.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/fares.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/revenue.dart';
import '../../domain/domain.dart';
import 'access_card.dart';
import 'assign_focus.dart';
import 'call_off.dart';
import 'departures.dart';
import 'desk_filter.dart';
import 'seat_stone.dart';
import 'stop_note.dart';

/// Runs something on the page below after this one has got out of the way.
typedef Leave = void Function(void Function(BuildContext page) next);

/// One batch: how full it is, who is coming, who leads, what it costs, and
/// what can be done with it at this moment.
class BatchDetail extends ConsumerStatefulWidget {
  const BatchDetail(this.batchId, {required this.leave, super.key});

  final String batchId;
  final Leave leave;

  @override
  ConsumerState<BatchDetail> createState() => _BatchDetailState();
}

class _BatchDetailState extends ConsumerState<BatchDetail> {
  final _callOffKey = GlobalKey();
  bool _callingOff = false;

  /// Takes the place of the other actions, and brings itself into view.
  void _startCallingOff() {
    setState(() => _callingOff = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _callOffKey.currentContext;
      if (panel == null || !panel.mounted) return;
      glideIntoView(panel);
    });
  }

  void _move(Departure d, BatchStatus status, String done) => widget.leave((page) {
    final moved = attemptDo(
      page,
      () => ref.read(batchesProvider.notifier).setStatus(d.batch.id, status),
    );
    if (moved) showToast(page, done, icon: Icons.check_rounded);
  });

  /// What keeps people from booking it, when something does.
  SalesStop? _stop;

  /// Out and back, though nobody ever marked it as started. Closing it is all
  /// that is left to do.
  bool _walked = false;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(departureProvider(widget.batchId));
    _stop = d == null || d.trek.isClosed ? null : ref.watch(salesStopProvider(d.trek.id));
    _walked = ref.watch(wasWalkedProvider(widget.batchId));
    if (d == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'This batch is no longer here, or it belongs to another organiser.',
          style: Type.body.soft(context),
        ),
      );
    }
    final now = ref.watch(clockProvider)();
    final live = d.isAhead || d.isOut;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(d, now: now),
        if (d.isAhead) ...[
          if (_stop case final stop?) ...[
            const SizedBox(height: 18),
            StopNote(title: stop.title(d.trek), detail: stop.detail),
          ],
          const SizedBox(height: 18),
          AccessCard(d.trek, open: d.trek.isClosed),
        ],
        const SizedBox(height: 10),
        ..._lines([
          _People(d, leave: widget.leave),
          if (live) _Leader(d, leave: widget.leave),
          if (!live) _Earned(d, leave: widget.leave),
          TrailRow(
            icon: Icons.currency_rupee_rounded,
            title: '${Format.inr(d.batch.priceInr)} a person',
            detail: 'Members pay ${Format.inr(fareFor(d.batch, heads: 1).total)} with GST',
          ),
          if (live)
            TrailRow(
              icon: Icons.place_outlined,
              title: d.batch.meetingPoint,
              detail: '${Format.day(d.batch.start)}, ${d.batch.reportTime}',
            ),
          if (d.batch.note.isNotEmpty)
            TrailRow(icon: Icons.sticky_note_2_outlined, title: d.batch.note),
        ], context),
        if (live) ...[
          const SizedBox(height: 18),
          if (_callingOff)
            Ascend(
              key: _callOffKey,
              child: CallOff(
                d,
                leave: widget.leave,
                onKeep: () => setState(() => _callingOff = false),
              ),
            )
          else ...[
            _main(d, now),
            const SizedBox(height: 10),
            _others(d, now),
          ],
        ],
      ],
    );
  }

  /// The one thing to do next, which depends on the day.
  Widget _main(Departure d, DateTime now) {
    final id = d.batch.id;
    final started = now.daysUntil(d.batch.start) <= 0;
    if (d.isOut || _walked) {
      return _walked || now.daysUntil(d.batch.end) <= 0
          ? SunButton(
              label: 'Mark as completed',
              onPressed: () => _move(
                d,
                BatchStatus.completed,
                '${d.trek.name} is completed. The bookings are closed.',
              ),
            )
          : SunButton(
              label: 'Open the batch room',
              onPressed: () => widget.leave((page) => page.push(Routes.room(id))),
            );
    }
    if (d.trek.isClosed) {
      return SunButton(label: 'Call off this batch', danger: true, onPressed: _startCallingOff);
    }
    if (started) {
      return SunButton(
        label: 'Mark as on the trail',
        onPressed: () => _move(d, BatchStatus.onTrail, '${d.trek.name} is on the trail.'),
      );
    }
    if (d.needsLeader) {
      return SunButton(
        label: 'Find a leader',
        onPressed: () => widget.leave((page) {
          ref.read(assignFocusProvider.notifier).show(id);
          page.push(Routes.assign);
        }),
      );
    }
    return d.left > 0 && _stop == null
        ? SunButton(label: 'Share the date', onPressed: () => _share(d))
        : SunButton(
            label: 'Open the batch room',
            onPressed: () => widget.leave((page) => page.push(Routes.room(id))),
          );
  }

  Widget _others(Departure d, DateTime now) {
    final id = d.batch.id;
    final canEdit = d.isAhead && !d.trek.isClosed && !_walked;
    final started = now.daysUntil(d.batch.start) <= 0;
    final sells = d.left > 0 && _stop == null;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (canEdit)
          QuietButton(
            label: 'Edit',
            icon: Icons.edit_outlined,
            onPressed: () => widget.leave((page) => page.push(Routes.editBatch(id))),
          ),
        // Unless the large button goes there already.
        if (d.isAhead && (d.trek.isClosed || started || d.needsLeader || sells))
          QuietButton(
            label: 'Batch room',
            icon: Icons.forum_outlined,
            onPressed: () => widget.leave((page) => page.push(Routes.room(id))),
          ),
        if (canEdit && d.needsLeader && sells)
          QuietButton(label: 'Share', icon: Icons.ios_share_rounded, onPressed: () => _share(d)),
        if (canEdit)
          QuietButton(
            label: 'Call off',
            icon: Icons.event_busy_outlined,
            danger: true,
            onPressed: _startCallingOff,
          ),
      ],
    );
  }

  /// The words an organiser would otherwise type out for every enquiry.
  void _share(Departure d) {
    final fare = fareFor(d.batch, heads: 1).total;
    Outside.share(
      context,
      '${d.trek.name}, ${Format.range(d.batch.start, d.batch.end)}\n'
      '${Format.days(d.batch.days)}, ${Format.inr(fare)} a person with GST\n'
      '${Format.plural(d.left, 'seat')} left. Meet at ${d.batch.meetingPoint}, '
      '${d.batch.reportTime}.\n'
      '${_accessInWords(d.trek)}'
      'Book it in Trekperience.\n\n'
      '$sampleTripNote',
      subject: '${d.trek.name}, ${Format.range(d.batch.start, d.batch.end)}',
    );
  }

  /// "Permit needed, checked on 1 Jan 2027." Whoever reads it far away has to
  /// know that too.
  static String _accessInWords(Trek trek) => [
    accessLook(trek).words,
    if (trek.checkedOn.isNotEmpty) ', checked on ${checkedDay(trek)}',
    '.\n',
  ].join();

  static List<Widget> _lines(List<Widget> rows, BuildContext context) => [
    for (final (i, row) in rows.indexed) ...[
      if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
      row,
    ],
  ];
}

class _Head extends StatelessWidget {
  const _Head(this.d, {required this.now});

  final Departure d;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final batch = d.batch;
    final days = now.daysUntil(batch.start);
    final (word, tone, icon) = switch (batch.status) {
      BatchStatus.open when days < 0 => ('Not marked as started', Tone.warn, Icons.flag_outlined),
      BatchStatus.open => ('Leaves ${whenInWords(days)}', Tone.sun, Icons.event_outlined),
      BatchStatus.onTrail => (
        'On the trail, day ${batch.dayNumberOn(now) ?? batch.days}',
        Tone.good,
        Icons.hiking_rounded,
      ),
      BatchStatus.completed => ('Completed', Tone.plain, Icons.check_rounded),
      BatchStatus.cancelled => ('Called off', Tone.danger, Icons.event_busy_outlined),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, top: 2),
          child: PaintIn(
            builder: (context, t) => SeatStone(
              capacity: batch.capacity,
              sold: d.sold,
              outside: batch.offlineSeats,
              width: 84,
              t: t,
              over: batch.isOver,
            ),
          ),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(d.trek.name, style: Type.title.ink(context))),
              const SizedBox(height: 4),
              Text('${d.dates}, ${Format.days(batch.days)}', style: Type.body.soft(context)),
              const SizedBox(height: 9),
              Tag(word, tone: tone, icon: icon),
              const SizedBox(height: 11),
              Text(d.seatsInWords, style: Type.bodyStrong.ink(context)),
              if (batch.offlineSeats > 0)
                Text(
                  '${d.heads} in the app, ${batch.offlineSeats} outside it',
                  style: Type.small.soft(context),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _People extends ConsumerWidget {
  const _People(this.d, {required this.leave});

  final Departure d;
  final Leave leave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(batchBookingsProvider(d.batch.id));
    final going = [
      for (final booking in bookings)
        if (!booking.isCancelled) booking,
    ];
    final gone = bookings.length - going.length;
    return TrailRow(
      leading: going.isEmpty
          ? null
          : AvatarStack(
              size: 30,
              max: 2,
              people: [
                for (final booking in going)
                  for (final person in booking.people)
                    (initials: _initials(person.name), role: Role.member),
              ],
            ),
      icon: Icons.groups_outlined,
      title: going.isEmpty
          ? 'Nobody has booked in the app yet'
          : '${Format.plural(d.heads, 'person', 'people')} in '
                '${Format.plural(going.length, 'booking')}',
      detail: gone == 0 ? null : '${Format.plural(gone, 'booking')} cancelled',
      onTap: bookings.isEmpty
          ? null
          : () => leave((page) {
              ref.read(deskFilterProvider.notifier).only(d.batch.id);
              page.go(Routes.desk);
            }),
    );
  }

  static String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final ends = {words.first, words.last};
    return [
      for (final word in ends)
        if (word.isNotEmpty) String.fromCharCode(word.runes.first),
    ].join().toUpperCase();
  }
}

class _Leader extends ConsumerWidget {
  const _Leader(this.d, {required this.leave});

  final Departure d;
  final Leave leave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leader = d.leader;
    if (leader == null) {
      final free = ref
          .watch(leaderOptionsProvider(d.batch.id))
          .where((option) => option.busyWith == null)
          .length;
      return TrailRow(
        icon: Icons.person_search_outlined,
        title: 'No leader yet',
        detail: free == 0
            ? 'Nobody is free on these days'
            : '${Format.plural(free, 'leader is', 'leaders are')} free on these days',
        onTap: () => leave((page) {
          ref.read(assignFocusProvider.notifier).show(d.batch.id);
          page.push(Routes.assign);
        }),
      );
    }
    return TrailRow(
      leading: Avatar(initials: leader.initials, role: leader.role, size: 40),
      title: '${leader.name} leads',
      detail: 'Tap to change',
      onTap: () => leave((page) {
        ref.read(assignFocusProvider.notifier).show(d.batch.id);
        page.push(Routes.assign);
      }),
      trailing: leader.phone.isEmpty
          ? null
          : RoundAction(
              icon: Icons.call_outlined,
              label: 'Call ${leader.name}',
              onPressed: () => Outside.call(context, leader.phone),
            ),
    );
  }
}

/// What a batch that is over brought in.
class _Earned extends ConsumerWidget {
  const _Earned(this.d, {required this.leave});

  final Departure d;
  final Leave leave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(batchBookingsProvider(d.batch.id));
    final earned = bookings.fold(0, (sum, booking) => sum + takingsOf(booking));
    final back = bookings.fold(0, (sum, booking) => sum + booking.returnedInr);
    return TrailRow(
      icon: Icons.account_balance_outlined,
      title: '${Format.inr(earned)} earned in the app',
      detail: back == 0 ? null : '${Format.inr(back)} went back to people who cancelled',
      onTap: earned == 0 ? null : () => leave((page) => page.push(Routes.payouts)),
    );
  }
}
