import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'assign_dock.dart';
import 'assign_focus.dart';
import 'assign_row.dart';
import 'departures.dart';
import 'face_flight.dart';
import 'leader_bench.dart';

/// Batches above, leaders on a bench below. Somebody is dragged up to a batch,
/// or the two are tapped one after the other in either order.
class AssignLeadersScreen extends ConsumerStatefulWidget {
  const AssignLeadersScreen({super.key});

  @override
  ConsumerState<AssignLeadersScreen> createState() => _AssignLeadersScreenState();
}

class _AssignLeadersScreenState extends ConsumerState<AssignLeadersScreen>
    with SingleTickerProviderStateMixin {
  final _page = GlobalKey();
  final _dock = GlobalKey();
  final _scroll = ScrollController();
  final _rows = <String, GlobalKey>{};
  final _slots = <String, GlobalKey>{};
  final _faces = <String, GlobalKey>{};
  late final _flight = FaceFlight(this)..whileHeld = _whileHeld;

  /// Who led each batch before this visit changed it. Stays in the list, so
  /// that a change can be seen and taken back.
  final _before = <String, String?>{};
  bool _all = false;

  /// Waiting for its other half.
  String? _leaderId, _batchId;

  /// A busy leader who was tapped for the chosen batch.
  String? _asked;

  /// The row the face in the hand hangs over, and the one a face flies to.
  String? _over, _incoming;
  Offset _finger = Offset.zero;

  /// How long the hand has rested near an edge of the list, in seconds.
  double _resting = 0;

  @override
  void initState() {
    super.initState();
    final focus = ref.read(assignFocusProvider);
    if (focus == null) return;
    _batchId = focus;
    _all = ref.read(departureProvider(focus))?.leader != null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(assignFocusProvider.notifier).show(null);
      final row = _rows[focus]?.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: .2);
    });
  }

  @override
  void dispose() {
    _flight.dispose();
    _scroll.dispose();
    super.dispose();
  }

  AppUser? _user(String? id) => id == null ? null : ref.read(userByIdProvider(id));

  /// Why [leader] cannot take [d], in words, or null when they can.
  String? _clash(AppUser leader, Departure d) {
    final clash = clashFor(
      leader.id,
      start: d.batch.start,
      days: d.batch.days,
      among: ref.read(batchesProvider),
      except: d.batch.id,
    );
    return clash == null
        ? null
        : clashInWords(
            leader,
            clash,
            myId: ref.read(currentUserProvider)?.id,
            trek: ref.read(trekByIdProvider(clash.trekId)),
          );
  }

  bool _welcome(AppUser leader, Departure d) =>
      d.leader?.id != leader.id && _clash(leader, d) == null;

  // In the hand

  void _lift(AppUser leader, Offset at) {
    Haptics.tap();
    _finger = at;
    _flight.take(leader, _centre(_faces[leader.id]) ?? _here(at));
    _flight.follow(_held(at));
    setState(() {
      _leaderId = _batchId = _asked = null;
      _over = null;
    });
  }

  void _move(Offset at) {
    _finger = at;
    _settleOver();
  }

  /// Works out which row the face is above, and pulls it a little towards the
  /// empty place there.
  void _settleOver() {
    final leader = _flight.face;
    if (leader == null || !_flight.isHeld) return;
    final over = _rowUnder(_finger);
    final d = over == null ? null : ref.read(departureProvider(over));
    final slot = d != null && _welcome(leader, d) ? _centre(_slots[over]) : null;
    final held = _held(_finger);
    _flight.follow(slot == null ? held : Offset.lerp(held, slot, .45)!);
    if (over != _over) {
      if (slot != null) Haptics.tick();
      setState(() => _over = over);
    }
  }

  /// Near the top or the foot of the list, the list comes to the hand.
  void _whileHeld(double seconds) {
    final page = _page.currentContext?.findRenderObject();
    final dock = _dock.currentContext?.findRenderObject();
    if (page is! RenderBox || dock is! RenderBox || !_scroll.hasClients) return;
    final y = _here(_finger).dy;
    final foot = page.globalToLocal(dock.localToGlobal(Offset.zero)).dy;
    final push = y > foot - 70 && y < foot
        ? (y - foot + 70) / 70
        : y < 190
        ? (y - 190) / 90
        : 0.0;
    // On the way up from the bench everyone passes the foot of the list. Only
    // a hand that rests there means it.
    _resting = push == 0 ? 0 : _resting + seconds;
    if (_resting < .3) return;
    final next = (_scroll.offset + push.clamp(-1, 1) * 520 * seconds).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if (next == _scroll.offset) return;
    _scroll.jumpTo(next);
    _settleOver();
  }

  /// The finger is gone, and nobody let go: back to the bench.
  void _takenAway() {
    if (_flight.isHeld) setState(() => _over = null);
    _letGo(Offset.zero);
  }

  void _letGo(Offset velocity) {
    final leader = _flight.face;
    if (leader == null || !_flight.isHeld) return;
    final d = _over == null ? null : ref.read(departureProvider(_over!));
    setState(() => _over = null);
    if (d != null && _welcome(leader, d)) {
      _put(leader, d);
      return;
    }
    final home = _centre(_faces[leader.id]);
    _flight.letGo(
      home ?? _flight.at,
      velocity: velocity * .2,
      onLanded: () {
        if (mounted) setState(() {});
      },
    );
  }

  // One after the other

  void _pickLeader(AppUser leader) {
    final d = _batchId == null ? null : ref.read(departureProvider(_batchId!));
    if (d == null) {
      Haptics.tick();
      setState(() => _leaderId = _leaderId == leader.id ? null : leader.id);
      return;
    }
    if (!_welcome(leader, d)) {
      Haptics.tap();
      setState(() => _asked = leader.id);
      return;
    }
    _send(leader, d);
  }

  void _pickBatch(Departure d) {
    final leader = _user(_leaderId);
    if (leader == null) {
      Haptics.tick();
      setState(() {
        _batchId = _batchId == d.batch.id ? null : d.batch.id;
        _asked = null;
      });
      return;
    }
    // Why not stands on the row already.
    _welcome(leader, d) ? _send(leader, d) : Haptics.tap();
  }

  /// From the bench to the batch without a hand.
  void _send(AppUser leader, Departure d) {
    final from = _centre(_faces[leader.id]);
    if (from != null && !Motion.reduced(context)) _flight.take(leader, from);
    _put(leader, d);
  }

  /// Saves first and flies after, so nothing is lost when someone leaves while
  /// the face is still in the air.
  void _put(AppUser leader, Departure d) {
    final id = d.batch.id, had = d.batch.leaderId;
    final saved = attemptDo(
      context,
      () => ref.read(batchesProvider.notifier).assignLeader(id, leader.id),
    );
    final slot = _centre(_slots[id]), flies = _flight.face != null;
    setState(() {
      _leaderId = _batchId = _asked = null;
      if (saved) _before.putIfAbsent(id, () => had);
      if (saved && flies && slot != null) _incoming = id;
    });
    if (!flies) {
      if (saved) Haptics.land();
      return;
    }
    _flight.letGo(
      saved && slot != null ? slot : _centre(_faces[leader.id]) ?? _flight.at,
      onLanded: () {
        if (!mounted) return;
        if (saved) Haptics.land();
        setState(() => _incoming = null);
      },
    );
  }

  /// Back to how it was before this visit. The face goes home.
  void _undo(Departure d) {
    final id = d.batch.id, before = _before[id], leader = d.leader;
    final from = _centre(_slots[id]);
    final undone = attemptDo(
      context,
      () => ref.read(batchesProvider.notifier).assignLeader(id, before),
    );
    if (!undone) return;
    Haptics.tap();
    setState(() => _before.remove(id));
    final home = leader == null ? null : _centre(_faces[leader.id]);
    if (leader == null || from == null || home == null || Motion.reduced(context)) return;
    _flight
      ..take(leader, from)
      ..letGo(
        home,
        onLanded: () {
          if (mounted) setState(() {});
        },
      );
  }

  void _takeOff() {
    final d = _batchId == null ? null : ref.read(departureProvider(_batchId!));
    if (d == null) return;
    final had = d.batch.leaderId;
    final done = attemptDo(
      context,
      () => ref.read(batchesProvider.notifier).assignLeader(d.batch.id, null),
    );
    if (!done) return;
    Haptics.land();
    setState(() => _before.putIfAbsent(d.batch.id, () => had));
  }

  // Where things are

  Offset _here(Offset global) {
    final page = _page.currentContext?.findRenderObject();
    return page is RenderBox ? page.globalToLocal(global) : global;
  }

  /// The face rides above the fingertip, or the hand would hide it.
  Offset _held(Offset finger) => _here(finger) - const Offset(0, 34);

  /// The middle of a slot, or of the face on a bench seat.
  Offset? _centre(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    final top = box.localToGlobal(Offset(box.size.width / 2, 0));
    return _here(top) + const Offset(0, AssignRow.slot / 2 + 5);
  }

  String? _rowUnder(Offset finger) {
    final dock = _dock.currentContext?.findRenderObject();
    if (dock is RenderBox && finger.dy > dock.localToGlobal(Offset.zero).dy) return null;
    for (final MapEntry(:key, :value) in _rows.entries) {
      final box = value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      // Where the face is, not the finger below it.
      final at = box.globalToLocal(finger - const Offset(0, 20));
      if (box.size.contains(at)) return key;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final batches = ref.watch(batchesProvider);
    final leaders = ref.watch(activeLeadersProvider);
    final ahead = [
      for (final d in ref.watch(departuresProvider))
        if ((d.isAhead || d.isOut) && !d.trek.isClosed) d,
    ];
    final shown = [
      for (final d in ahead)
        if (_all || d.leader == null || _before.containsKey(d.batch.id)) d,
    ];
    final chosen = ahead.where((d) => d.batch.id == _batchId).firstOrNull;
    final picked = leaders.where((leader) => leader.id == _leaderId).firstOrNull;
    return Scaffold(
      body: Stack(
        key: _page,
        children: [
          Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    const TrailBar(title: 'Leaders'),
                    SliverPadding(
                      padding: Space.pageOf(context).copyWith(top: 4, bottom: 14),
                      sliver: SliverToBoxAdapter(child: _top(context, ahead)),
                    ),
                    if (shown.isEmpty)
                      SliverPadding(
                        padding: Space.pageOf(context),
                        sliver: SliverToBoxAdapter(child: _nothing(context, ahead)),
                      )
                    else
                      SliverPadding(
                        // The rows bring a margin of their own.
                        padding: EdgeInsets.symmetric(
                          horizontal: Space.sideOf(context) - Space.gutter,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            children: [
                              for (final (i, d) in shown.indexed)
                                Ascend(
                                  key: _rows.putIfAbsent(d.batch.id, GlobalKey.new),
                                  order: i,
                                  child: _row(d, today, leaders, picked),
                                ),
                            ],
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 28)),
                  ],
                ),
              ),
              if (ahead.isNotEmpty)
                KeyedSubtree(
                  key: _dock,
                  child: AssignDock(
                    leaders: leaders,
                    ahead: {
                      for (final leader in leaders)
                        leader.id: batches
                            .where((b) => b.leaderId == leader.id && !b.isOver)
                            .length,
                    },
                    faces: {
                      for (final leader in leaders)
                        leader.id: _faces.putIfAbsent(leader.id, GlobalKey.new),
                    },
                    picked: picked,
                    chosen: chosen,
                    clashes: chosen == null
                        ? const {}
                        : {for (final leader in leaders) leader.id: ?_clash(leader, chosen)},
                    asked: leaders.where((leader) => leader.id == _asked).firstOrNull,
                    held: _flight.face?.id,
                    onPick: _pickLeader,
                    onDrop: () => setState(() => _leaderId = null),
                    onTakeOff: _takeOff,
                    onLift: _lift,
                    onMove: _move,
                    onLetGo: _letGo,
                    onTakenAway: _takenAway,
                  ),
                ),
            ],
          ),
          FlyingFace(_flight, size: AssignRow.slot),
        ],
      ),
    );
  }

  Widget _top(BuildContext context, List<Departure> ahead) {
    final without = ref.watch(leaderlessProvider).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text('Leaders', style: Type.display.ink(context))),
        if (ahead.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            without == 0
                ? 'Every batch has someone to lead it.'
                : without == 1
                ? '1 batch has nobody to lead it.'
                : '$without batches have nobody to lead them.',
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 16),
          Segments<bool>(
            options: const {false: 'No leader', true: 'All batches'},
            value: _all,
            onChanged: (all) => setState(() => _all = all),
          ),
        ],
      ],
    );
  }

  Widget _nothing(BuildContext context, List<Departure> ahead) => ahead.isEmpty
      ? EmptyState(
          title: 'No batches ahead',
          message: 'Open a date first. Then you can give it a leader.',
          action: 'Open a batch',
          onAction: () => context.push(Routes.newBatch),
        )
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(Icons.done_all_rounded, size: 34, color: context.palette.good),
              const SizedBox(height: 12),
              Text('Nobody is missing', style: Type.heading.ink(context)),
              const SizedBox(height: 4),
              Text(
                'To swap a leader, look at all batches.',
                textAlign: TextAlign.center,
                style: Type.small.soft(context),
              ),
            ],
          ),
        );

  Widget _row(Departure d, DateTime today, List<AppUser> leaders, AppUser? picked) {
    final id = d.batch.id;
    final candidate = _flight.isHeld ? _flight.face : picked;
    return AssignRow(
      departure: d,
      leader: d.leader,
      arriving: _incoming == id,
      daysAway: math.max(0, today.daysUntil(d.batch.start)),
      free: leaders.where((leader) => _clash(leader, d) == null).length,
      candidate: candidate,
      clash: candidate == null ? null : _clash(candidate, d),
      over: _over == id,
      chosen: _batchId == id,
      slotKey: _slots.putIfAbsent(id, GlobalKey.new),
      onTap: () => _pickBatch(d),
      onUndo: _before.containsKey(id) && _incoming != id ? () => _undo(d) : null,
    );
  }
}
