import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show toBeginningOfSentenceCase;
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
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/room.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../data/weather/weather_provider.dart';
import '../../domain/domain.dart';
import 'batch_gate.dart';
import 'briefing_card.dart';
import 'briefing_note.dart';
import 'briefing_plan.dart';
import 'group_hill.dart';
import 'incident_hill.dart';
import 'leader_batches.dart';
import 'start_dial.dart';
import 'trail_day.dart';

/// Tomorrow, written for the leader from the itinerary: they turn the wheel to
/// the hour they want to walk, add a word, and pin it in the batch room.
class BriefingScreen extends ConsumerStatefulWidget {
  const BriefingScreen({required this.batchId, super.key});

  final String batchId;

  @override
  ConsumerState<BriefingScreen> createState() => _BriefingScreenState();
}

class _BriefingScreenState extends ConsumerState<BriefingScreen> {
  /// The day they picked where there are two. Null is the later one.
  int? _number;

  @override
  Widget build(BuildContext context) {
    final batch = ref.watch(batchByIdProvider(widget.batchId));
    final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId));
    if (batch == null || trek == null) {
      return const ClosedPage(
        title: 'Briefing',
        what: 'This batch is gone',
        why: 'It is not on the calendar any more.',
      );
    }
    if (!ref.watch(runsBatchProvider(batch.id)) ||
        !ref.watch(guardProvider).can(Permission.briefBatch)) {
      return const ClosedPage(
        title: 'Briefing',
        what: 'Someone else briefs this batch',
        why: 'Its leader and its organiser write the plan. It is pinned in the batch room.',
      );
    }
    final here = ref.whereabouts(batch);
    final days = daysToBrief(
      trek,
      batch,
      ref.watch(clockProvider)(),
      hasSetOff: here != null && here.where.phase != WalkPhase.before,
    );
    if (days.isEmpty) {
      return ClosedPage(
        title: 'Briefing',
        what: batch.isOver ? 'This trek is over' : 'No day left to brief',
        why: batch.isOver
            ? 'It ended on ${Format.day(batch.end)}.'
            : 'Today is the last day on the trail. Get everyone down, then close the trek on '
                  'your home page.',
      );
    }
    final picked = days.firstWhere((one) => one.day.number == _number, orElse: () => days.last);
    return _BriefingPage(
      key: ValueKey(picked.day.number),
      batch: batch,
      day: picked.day,
      date: picked.date,
      days: [for (final one in days) one.day.number],
      onDay: (number) => setState(() => _number = number),
    );
  }
}

enum _Hand { start, turn }

class _BriefingPage extends ConsumerStatefulWidget {
  const _BriefingPage({
    required this.batch,
    required this.day,
    required this.date,
    required this.days,
    required this.onDay,
    super.key,
  });

  final Batch batch;
  final TrailDay day;
  final DateTime date;
  final List<int> days;
  final ValueChanged<int> onDay;

  @override
  ConsumerState<_BriefingPage> createState() => _BriefingPageState();
}

class _BriefingPageState extends ConsumerState<_BriefingPage> {
  late final List<Carry> _choices = daypackFor(widget.day.trek, widget.date.month, gearCatalog);
  late final Set<String> _carry = {
    for (final one in _choices)
      if (one.usual) one.name,
  };
  final _words = TextEditingController();

  /// The whole note in the leader's own wording. Empty while the plan writes it.
  final _own = TextEditingController();
  bool _isOwn = false;

  final _cardKey = GlobalKey();
  var _hand = _Hand.start;
  late DateTime _start;

  /// Null follows the start.
  DateTime? _turn;

  @override
  void initState() {
    super.initState();
    _start = BriefingPlan.usual(widget.day, widget.date, widget.batch).start;
    // What is up already is what they go on from, not a fresh plan beside it.
    if (_posted(ref.read(roomProvider(widget.batch.id))) case final note?) {
      final told = BriefingNote.read(note.text, date: widget.date)!;
      _start = told.start;
      _turn = told.turnBy;
      _own.text = note.text;
      _isOwn = true;
    }
    _words.addListener(_redraw);
    _own.addListener(_redraw);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _words.dispose();
    _own.dispose();
    super.dispose();
  }

  /// The briefing for this day that is up in the room, if there is one.
  RoomMessage? _posted(List<RoomMessage> room) => room
      .where(
        (message) =>
            message.pinned &&
            BriefingNote.read(message.text, date: widget.date)?.day == widget.day.number,
      )
      .lastOrNull;

  BriefingPlan get _plan =>
      BriefingPlan(day: widget.day, date: widget.date, start: _start, turnBy: _turn);

  void _dialled(int minutes) {
    final time = DateTime(widget.date.year, widget.date.month, widget.date.day, 0, minutes);
    setState(() => _hand == _Hand.start ? _start = time : _turn = time);
    if (_isOwn) {
      _own.text = BriefingNote.retime(_own.text, start: _start, turnBy: _plan.turnBy);
    }
  }

  String _write(BriefingPlan plan) => BriefingNote(
    day: widget.day,
    date: widget.date,
    start: plan.start,
    turnBy: plan.turnBy,
    sunrise: plan.sun.sunrise,
    sunset: plan.sun.sunset,
    weather: weatherSentence(ref.watch(weatherProvider(widget.day.trek.id)).value, widget.date),
    carry: [
      if (widget.day.walks)
        for (final one in _choices)
          if (_carry.contains(one.name)) one.name,
    ],
    words: _words.text,
  ).write();

  Future<void> _pin(String text) async {
    final room = ref.read(roomProvider(widget.batch.id).notifier);
    final old = [
      for (final message in ref.read(roomProvider(widget.batch.id)))
        if (message.pinned && BriefingNote.isOne(message.text)) message.id,
    ];
    FocusManager.instance.primaryFocus?.unfocus();
    // The card first, so that they see the pin land on it.
    if (_cardKey.currentContext case final card?) {
      await Scrollable.ensureVisible(
        card,
        duration: Motion.reduced(context) ? Duration.zero : Motion.base,
        curve: Motion.cross,
        alignment: .2,
      );
    }
    if (!mounted) return;
    attemptDo(context, () {
      final note = room.send(text);
      // One plan at a time: yesterday's comes down when today's goes up.
      old.forEach(room.pin);
      room.pin(note.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day, plan = _plan;
    final text = _isOwn ? _own.text.trim() : _write(plan);
    final room = ref.watch(roomProvider(widget.batch.id));
    final posted = _posted(room);
    final isUp = posted != null && posted.text == text;
    final now = ref.watch(clockProvider)();
    final hour = plan.start.hour + plan.start.minute / 60;
    final me = ref.watch(currentUserProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(day.trek.scene, hour),
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  // The light in the scene is the light they will walk in.
                  TweenAnimationBuilder(
                    tween: Tween(end: hour),
                    duration: Motion.reduced(context) ? Duration.zero : Motion.base,
                    builder: (context, hour, _) => _header(plan, hour, now),
                  ),
                  SliverPadding(
                    padding: Space.page.copyWith(bottom: 32),
                    sliver: SliverList.list(
                      children: Ascend.all([
                        if (widget.days.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Segments(
                              options: {widget.days.first: 'Today', widget.days.last: 'Tomorrow'},
                              value: day.number,
                              onChanged: widget.onDay,
                            ),
                          ),
                        if (plan.turnBy != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Segments(
                              options: const {_Hand.start: 'Start', _Hand.turn: 'Turn round'},
                              value: _hand,
                              onChanged: (hand) => setState(() => _hand = hand),
                            ),
                          ),
                        _dial(plan),
                        const SizedBox(height: 20),
                        _Consequences(plan, hand: _hand),
                        if (!_isOwn) ..._parts(),
                        KeyedSubtree(key: _cardKey, child: const SizedBox(height: 30)),
                        if (_isOwn && !isUp)
                          ..._ownWords(text)
                        else ...[
                          BriefingCard(
                            text: text,
                            author: me?.name ?? '',
                            role: me?.role ?? Role.leader,
                            isPinned: isUp,
                            state: isUp
                                ? 'Pinned ${Format.ago(posted.at, now)}'
                                : 'This is what they will see',
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: QuietButton(
                              label: isUp ? 'Write it again' : 'Change the wording',
                              icon: Icons.edit_outlined,
                              onPressed: () => setState(() {
                                if (isUp) {
                                  _isOwn = false;
                                } else {
                                  _own.text = text;
                                  _isOwn = true;
                                }
                              }),
                            ),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            BottomDock(
              child: isUp
                  ? SunButton(
                      label: 'Open the room',
                      icon: Icons.forum_outlined,
                      onPressed: () => context.push(Routes.room(widget.batch.id)),
                    )
                  : SunButton(
                      label: posted == null ? 'Pin it in the room' : 'Pin the new version',
                      icon: Icons.push_pin_outlined,
                      onPressed: text.isEmpty ? null : () => _pin(text),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BriefingPlan plan, double hour, DateTime now) {
    final screen = MediaQuery.sizeOf(context), day = widget.day;
    final height = math.min(330.0, screen.height * .42);
    final group = ref.watch(groupProvider(widget.batch.id));
    return SceneHeader(
      scene: day.trek.scene,
      hour: hour,
      height: height + (Navigator.of(context).canPop() ? 46 : 0),
      kicker: Text('Day ${day.number}, ${Format.day(widget.date)}'),
      title: switch (now.daysUntil(widget.date)) {
        0 => 'Today',
        1 => 'Tomorrow',
        _ => 'The first day',
      },
      detail: day.plan.title,
      foot: HillFoot(
        height: height * .5,
        // The names under the hill have a fixed height. The page below says the
        // same at any size.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.05,
          child: GroupHill(
            day: day,
            km: 0,
            mark: day.goal,
            times: DayTimes(day, start: plan.start),
            hour: hour,
            walkers: [for (final entry in group) (name: entry.participant.name, flagged: false)],
            label: plan.outcome,
          ),
        ),
      ),
    );
  }

  Widget _dial(BriefingPlan plan) {
    final day = widget.day, onStart = _hand == _Hand.start;
    final shown = onStart ? plan.start : plan.turnBy!;
    return StartDial(
      label: onStart
          ? (day.walks
                ? 'We walk at'
                : day.plan.hours > 0
                ? 'We leave at'
                : 'Be ready at')
          : 'Turn round at',
      minutes: shown.hour * 60 + shown.minute,
      lowest: onStart ? 0 : plan.start.hour * 60 + plan.start.minute + StartDial.step,
      sunrise: plan.sun.sunrise.hour + plan.sun.sunrise.minute / 60,
      sunset: plan.sun.sunset.hour + plan.sun.sunset.minute / 60,
      onChanged: _dialled,
    );
  }

  List<Widget> _parts() => [
    if (widget.day.walks) ...[
      const SectionTitle('In the daypack'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final one in _choices)
            PickChip(
              label: toBeginningOfSentenceCase(one.name.replaceFirst(RegExp('^a '), '')),
              picked: _carry.contains(one.name),
              onTap: () => setState(
                () => _carry.contains(one.name) ? _carry.remove(one.name) : _carry.add(one.name),
              ),
            ),
        ],
      ),
    ],
    const SizedBox(height: 26),
    Entry(
      label: 'Anything to add',
      controller: _words,
      hint: 'Tea is at six. Fill your bottles the night before.',
      lines: 2,
      maxLength: 200,
    ),
  ];

  List<Widget> _ownWords(String text) {
    final told = BriefingNote.read(text, date: widget.date);
    return [
      Entry(label: 'In your own words', controller: _own, lines: 12, maxLength: 1200),
      const SizedBox(height: 10),
      if (told == null || told.day != widget.day.number) ...[
        Text(
          'Keep "Day ${widget.day.number}" at the start and "walk at ${Format.time(_start)}" '
          'somewhere. Your home page reads the plan from them.',
          style: Type.small.copyWith(color: context.palette.warn),
        ),
        const SizedBox(height: 10),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: QuietButton(
          label: 'Write it from the plan again',
          icon: Icons.restart_alt_rounded,
          onPressed: () => setState(() => _isOwn = false),
        ),
      ),
    ];
  }
}

/// What the times on the wheel lead to, and what to look out for.
class _Consequences extends StatelessWidget {
  const _Consequences(this.plan, {required this.hand});

  final BriefingPlan plan;
  final _Hand hand;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return AnimatedSize(
      duration: Motion.reduced(context) ? Duration.zero : Motion.base,
      curve: Motion.ascend,
      alignment: Alignment.topCenter,
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(plan.outcome, style: Type.body.ink(context)),
            const SizedBox(height: 4),
            Text(
              hand == _Hand.start
                  ? 'Estimated from the itinerary, halts included.'
                  : 'Wherever you are by then, you go back. Suggested: an hour after you should be '
                        'there, and early enough for an hour of light at the end.',
              style: Type.small.soft(context),
            ),
            for (final caution in plan.cautions)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      caution.isGrave ? Icons.warning_amber_rounded : Icons.flashlight_on_rounded,
                      size: 21,
                      color: caution.isGrave ? c.danger : c.warn,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        caution.text,
                        style: Type.body.copyWith(color: caution.isGrave ? c.danger : c.warn),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
