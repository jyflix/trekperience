import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../data/live/position_source.dart';
import '../../data/store/health.dart';
import '../../domain/domain.dart';
import 'batch_gate.dart';
import 'check_draft.dart';
import 'check_drafts.dart';
import 'checkup_page.dart';
import 'every_minute.dart';
import 'health_rounds.dart';
import 'leader_batches.dart';
import 'leave.dart';
import 'raise_sheet.dart';
import 'round_height.dart';
import 'round_strip.dart';
import 'round_summary.dart';

/// The oximeter goes round: one person at a time, each on a page of their own,
/// and at the end the whole group next to each other.
///
/// The path may ask for somebody: `?person=` opens at them, ready to measure.
class HealthRoundScreen extends StatelessWidget {
  const HealthRoundScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) => BatchGate(
    batchId: batchId,
    title: 'Health round',
    builder: (batch, trek) => EveryMinute(
      builder: (context, ref, now) => _Round(batch: batch, trek: trek, now: now),
    ),
  );
}

class _Round extends ConsumerStatefulWidget {
  const _Round({required this.batch, required this.trek, required this.now});

  final Batch batch;
  final Trek trek;
  final DateTime now;

  @override
  ConsumerState<_Round> createState() => _RoundState();
}

class _RoundState extends ConsumerState<_Round> {
  PageController? _pages;
  int _at = 0;

  /// The moment that says which round this is. It does not turn into the next
  /// one in the middle of a check.
  late DateTime _opened = widget.now;

  /// People being measured a second time in this round.
  final _again = <String>{};
  final _keys = <String, GlobalKey<CheckupPageState>>{};

  /// How high the phone says it is, and the height the leader picked. Their
  /// word goes first.
  int? _found, _picked;

  @override
  void initState() {
    super.initState();
    ref.read(positionSourceProvider).current().then((fix) {
      if (mounted) setState(() => _found = fix?.altitudeM?.round());
    }, onError: (Object _) {});
  }

  @override
  void didUpdateWidget(_Round old) {
    super.didUpdateWidget(old);
    final due = HealthRound.beginningAt(widget.now);
    if (due == HealthRound.beginningAt(_opened)) return;
    // One with everybody in it has nothing left to finish. Its summary may still
    // be read for a moment.
    final isFinished = _again.isEmpty && _roundAt(_opened).isComplete;
    final stays = isFinished ? const Duration(minutes: 15) : HealthRound.overtime;
    if (widget.now.difference(due) <= stays) return;
    _opened = widget.now;
    _again.clear();
    // New pages, or the dials would go on showing the old numbers.
    _keys.clear();
    final people = _roundAt(_opened).people;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _go(_firstLeft(people) ?? people.length);
    });
  }

  HealthRound _roundAt(DateTime time) => HealthRound.at(
    time,
    group: [for (final entry in ref.read(groupProvider(widget.batch.id))) entry.participant],
    readings: ref.read(batchHealthProvider(widget.batch.id)),
  );

  /// Opens at whoever was asked for, else at the first one left, else at the
  /// whole group.
  PageController _open(List<Checkup> people) {
    final asked = GoRouterState.of(context).uri.queryParameters['person'];
    final wanted = people.indexWhere((one) => one.person.id == asked);
    if (wanted >= 0 && people[wanted].now != null) _again.add(people[wanted].person.id);
    _at = wanted >= 0 ? wanted : _firstLeft(people) ?? people.length;
    return PageController(initialPage: _at);
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  bool _isLeft(Checkup one) => one.now == null || _again.contains(one.person.id);

  int? _firstLeft(List<Checkup> people, {int from = 0}) {
    for (var i = 0; i < people.length; i++) {
      final at = (from + i) % people.length;
      if (_isLeft(people[at])) return at;
    }
    return null;
  }

  void _go(int to) {
    FocusManager.instance.primaryFocus?.unfocus();
    final pages = _pages!;
    // Flying past eight people on the way to the ninth helps nobody.
    if (Motion.reduced(context) || (to - _at).abs() > 1) {
      pages.jumpToPage(to);
    } else {
      pages.animateToPage(to, duration: Motion.settle, curve: Motion.cross);
    }
  }

  void _save(HealthRound round, Checkup one, CheckDraft draft, int altitudeM) {
    final reading = attempt(
      context,
      () => ref
          .read(healthProvider.notifier)
          .add(
            batchId: widget.batch.id,
            participantId: one.person.id,
            spo2: draft.spo2!,
            pulse: draft.pulse!,
            score: draft.score,
            altitudeM: altitudeM,
            note: draft.note,
          ),
    );
    if (reading == null) return;
    Haptics.land();
    ref.read(checkDraftsProvider.notifier).drop(one.person.id);
    setState(() => _again.remove(one.person.id));
    if (reading.needsAttention) {
      // Nobody is waved on from a flag: its reasons come into view first.
      _keyOf(one).currentState?.showFlag();
    } else {
      _next(round);
    }
  }

  /// On to whoever is left, or to the whole group. Counted without the person
  /// who was just saved: the round is from before that.
  void _next(HealthRound round) {
    final done = round.people.elementAtOrNull(_at)?.person.id;
    for (var i = 1; i < round.people.length; i++) {
      final to = (_at + i) % round.people.length;
      final one = round.people[to];
      if (one.person.id != done && _isLeft(one)) return _go(to);
    }
    _go(round.people.length);
  }

  GlobalKey<CheckupPageState> _keyOf(Checkup one) =>
      _keys.putIfAbsent(one.person.id, GlobalKey<CheckupPageState>.new);

  @override
  Widget build(BuildContext context) {
    final batch = widget.batch, now = widget.now;
    final round = ref.round(batch.id, at: _opened);
    final readings = ref.watch(batchHealthProvider(batch.id));
    final drafts = ref.watch(checkDraftsProvider);
    final here = ref.whereabouts(batch);
    final planned = here?.where.altitudeM ?? widget.trek.base.altitudeM;
    final altitudeM = _picked ?? _found ?? planned;
    final counts = scoreCounts(now, here?.day, here?.times);
    final people = round.people;
    final pages = _pages ??= _open(people);
    final up = people.elementAtOrNull(_at);

    CheckDraft draftOf(Checkup one) => CheckDrafts.fresh(drafts[one.person.id], _opened);

    return ScreenLight(
      child: Scaffold(
        bottomNavigationBar: needsRoomToWrite(context)
            ? null
            : BottomDock(
                child: up == null
                    ? _closing(round)
                    : _isLeft(up)
                    ? _saving(round, up, draftOf(up), altitudeM)
                    : _passing(round),
              ),
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: _Top(name: round.name, done: round.done, total: people.length),
            ),
            RoundStrip(people: people, at: _at, onPick: _go),
            Expanded(
              child: PageView.builder(
                controller: pages,
                itemCount: people.length + 1,
                onPageChanged: (to) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Haptics.tick();
                  setState(() => _at = to);
                },
                itemBuilder: (context, i) {
                  if (i == people.length) {
                    return RoundSummary(batch: batch, round: round, now: now, onPick: _go);
                  }
                  final one = people[i];
                  return CheckupPage(
                    key: _keyOf(one),
                    one: one,
                    draft: draftOf(one),
                    measuring: _isLeft(one),
                    altitudeM: altitudeM,
                    counts: counts,
                    now: now,
                    others: readings,
                    height: RoundHeight(
                      altitudeM: altitudeM,
                      source: _picked != null
                          ? HeightFrom.leader
                          : _found != null
                          ? HeightFrom.phone
                          : HeightFrom.plan,
                      day: here?.day,
                      saved: _isLeft(one) ? null : one.now?.altitudeM,
                      onPick: (metres) => setState(() => _picked = metres),
                    ),
                    onChanged: (edit) =>
                        ref.read(checkDraftsProvider.notifier).change(one.person.id, _opened, edit),
                    onAgain: () => setState(() => _again.add(one.person.id)),
                    onRaise: () => raiseIncident(
                      context,
                      batch: batch,
                      kind: _altitudeLikely(one, draftOf(one)) ? IncidentKind.altitude : null,
                      people: [one.person],
                      note: _numbers(one, draftOf(one)),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _saving(HealthRound round, Checkup one, CheckDraft draft, int altitudeM) =>
      switch (draft.missing) {
        final missing? => QuietButton(
          label: missing,
          expand: true,
          onPressed: () => _keyOf(one).currentState?.showMissing(),
        ),
        null => SunButton(
          label: 'Save ${_first(one)}',
          icon: Icons.check_rounded,
          onPressed: () => _save(round, one, draft, altitudeM),
        ),
      };

  Widget _passing(HealthRound round) {
    final left = _firstLeft(round.people, from: _at + 1);
    return SunButton(
      label: left == null ? 'See the whole group' : 'On to ${_first(round.people[left])}',
      onPressed: () => _go(left ?? round.people.length),
    );
  }

  Widget _closing(HealthRound round) {
    final left = _firstLeft(round.people);
    return left == null
        ? SunButton(label: 'Done', onPressed: () => leaveTool(context))
        : SunButton(label: 'On to ${_first(round.people[left])}', onPressed: () => _go(left));
  }

  static String _first(Checkup one) => one.person.name.split(' ').first;

  bool _altitudeLikely(Checkup one, CheckDraft draft) =>
      ((_isLeft(one) ? draft.score : one.now?.score) ?? const LakeLouise()).hasAms;

  /// What was measured, for the note of an incident: whoever answers it wants
  /// the numbers first.
  String _numbers(Checkup one, CheckDraft draft) {
    final saved = _isLeft(one) ? null : one.now;
    final spo2 = saved?.spo2 ?? draft.spo2, pulse = saved?.pulse ?? draft.pulse;
    final score = saved?.score ?? draft.score;
    return [
      if (spo2 != null) 'Oxygen $spo2%',
      if (pulse != null) 'pulse $pulse',
      if (score != null) 'symptoms ${score.total} of 12',
    ].join(', ');
  }
}

/// The name of the round and how far it has come.
class _Top extends StatelessWidget {
  const _Top({required this.name, required this.done, required this.total});

  final String name;
  final int done, total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context).copyWith(top: 7, bottom: 7),
    child: Row(
      children: [
        RoundAction(
          icon: Icons.arrow_back_rounded,
          label: 'Back',
          onPressed: () => leaveTool(context),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SnugText(name, style: Type.heading.ink(context)),
                Text('$done of $total done', style: Type.small.soft(context)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
