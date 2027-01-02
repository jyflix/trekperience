import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/hold_still.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/headcounts.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'batch_gate.dart';
import 'count_draft.dart';
import 'every_minute.dart';
import 'head_ring.dart';
import 'headcount_middle.dart';
import 'headcount_result.dart';
import 'incident_moves.dart';
import 'incident_words.dart';
import 'leader_batches.dart';
import 'leave.dart';
import 'missing_person.dart';
import 'protocol_sheet.dart';
import 'protocols.dart';
import 'raise_sheet.dart';
import 'today_ahead.dart' show openRoster;

/// Is everyone here? By name, or as fast as a thumb can tap. Ends with a closed
/// ring or with somebody to look for, and the safety desk can read either.
class HeadcountScreen extends StatelessWidget {
  const HeadcountScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) => BatchGate(
    batchId: batchId,
    title: 'Headcount',
    builder: (batch, _) => EveryMinute(
      builder: (context, _, now) => _Counting(batch: batch, now: now),
    ),
  );
}

enum _Way { names, taps }

class _Counting extends ConsumerStatefulWidget {
  const _Counting({required this.batch, required this.now});

  final Batch batch;
  final DateTime now;

  @override
  ConsumerState<_Counting> createState() => _CountingState();
}

class _CountingState extends ConsumerState<_Counting> {
  _Way _way = _Way.names;
  final _seen = <String>{};
  int _taps = 0;

  /// The count this visit ended with. Null while counting.
  Headcount? _noted;

  /// When the count they go on with was broken off. Null for a fresh one.
  DateTime? _brokenOff;
  late final _drafts = ref.read(countDraftsProvider.notifier);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final last = ref.read(batchHeadcountsProvider(widget.batch.id)).firstOrNull;
    if (_drafts.of(widget.batch.id, lastCount: last?.at) case final draft?) {
      _brokenOff = draft.at;
      _way = draft.byTaps ? _Way.taps : _Way.names;
      _seen.addAll(draft.seen);
      _taps = draft.taps;
    } else if (ref.read(missingProvider(widget.batch.id)).isNotEmpty) {
      // Somebody is still missing from the last count: that is where it goes on.
      _takeUp();
    }
  }

  /// Makes a change to the count that waits here until it is noted, also when
  /// they leave or the phone closes the app.
  void _count(VoidCallback change) {
    setState(change);
    _drafts.keep(widget.batch.id, byTaps: _way == _Way.taps, seen: _seen, taps: _taps);
  }

  /// Shows the last count and goes on from there.
  void _takeUp() {
    final missing = {
      for (final entry in ref.read(missingProvider(widget.batch.id))) entry.participant.id,
    };
    _noted = ref.read(batchHeadcountsProvider(widget.batch.id)).first;
    _seen
      ..clear()
      ..addAll([
        for (final entry in ref.read(groupProvider(widget.batch.id)))
          if (!missing.contains(entry.participant.id)) entry.participant.id,
      ]);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Notes the count with everybody in [here].
  void _note(Set<String> here) {
    final count = attempt(
      context,
      () => ref.read(headcountsProvider.notifier).record(batchId: widget.batch.id, here: here),
    );
    if (count == null) return;
    _drafts.drop(widget.batch.id);
    count.everyoneHere ? Haptics.land() : Haptics.strike();
    setState(() => _noted = count);
    // What was noted stands at the top.
    _scroll.glideTo(0);
  }

  void _toggle(Participant person) {
    Haptics.tick();
    _count(() {
      if (!_seen.remove(person.id)) _seen.add(person.id);
    });
  }

  /// Somebody turned up after all. Noted at once: the desk may be looking too.
  void _found(Participant person) {
    _seen.add(person.id);
    _note({..._seen});
  }

  void _restart() => _count(() {
    _noted = null;
    _brokenOff = null;
    _seen.clear();
    _taps = 0;
  });

  void _raise(List<Participant> missing) =>
      raiseLost(context, batch: widget.batch, people: missing, at: _noted?.at ?? widget.now);

  /// Ends the search for somebody who is back.
  void _callOff(Incident call) =>
      moveOn(context, ref, call, IncidentStatus.resolved, picked: const {backWithTheGroup});

  @override
  Widget build(BuildContext context) {
    final batch = widget.batch, now = widget.now;
    // Whoever is found may be noted from the call about them as well.
    ref.listen(batchHeadcountsProvider(batch.id), (_, counts) {
      if (_noted != null && counts.firstOrNull?.id != _noted!.id) setState(_takeUp);
    });
    final entries = ref.watch(groupProvider(batch.id));
    final people = [for (final entry in entries) entry.participant];
    final ids = {for (final person in people) person.id};
    final counting = _noted == null;
    final byTaps = counting && _way == _Way.taps;
    final seen = byTaps
        ? {for (final person in people.take(_taps)) person.id}
        : _seen.intersection(ids);
    final missing = [
      for (final entry in entries)
        if (!seen.contains(entry.participant.id)) entry,
    ];
    final absent = ref.watch(headsProvider(batch.id)) - people.length;
    final closed = !counting && missing.isEmpty;
    final ended = counting ? null : ref.watch(endedSearchesProvider(batch.id)).firstOrNull;
    final open = ref.watch(ongoingSearchProvider(batch.id));
    final uncalled = [for (final entry in ref.watch(uncalledProvider(batch.id))) entry.participant];

    return ScreenLight(
      child: Scaffold(
        bottomNavigationBar: BottomDock(
          child: counting
              ? (byTaps ? _tapDock(people) : _nameDock(people, missing.length))
              : _notedDock(closed: closed, ended: ended?.call, open: open, uncalled: uncalled),
        ),
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) => ListView(
              controller: _scroll,
              padding: Space.pageOf(context).copyWith(top: 7, bottom: 28),
              children: [
                _Top(said: _last(now)),
                const SizedBox(height: 14),
                Grow(
                  duration: Motion.settle,
                  child: counting
                      ? _ways()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            HeadcountResult(count: _noted!, missing: missing, now: now),
                            if (ended != null)
                              StillSearching(
                                ended.about,
                                onClose: closed ? null : () => _callOff(ended.call),
                              ),
                            // Whoever is left moves up to where the one who has been
                            // found stood.
                            HoldStill(
                              of: missing.length,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final entry in missing)
                                    MissingPerson(
                                      key: ValueKey(entry.participant.id),
                                      entry: entry,
                                      now: now,
                                      bookerIsHere: entry.booking.people.any(
                                        (person) => person.isSelf && seen.contains(person.id),
                                      ),
                                      named: missing.length > 1,
                                      onFound: () => _found(entry.participant),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                _CountsTaps(
                  key: ValueKey(byTaps),
                  label: byTaps ? 'Count one more. $_taps of ${people.length}' : null,
                  onTap: _tap,
                  child: HeadRing(
                    people: people,
                    seen: seen,
                    // What is left over under the title and the switch.
                    height: box.maxHeight - 60 - 14 - 48 - 12 - 62,
                    numbered: byTaps,
                    gathered: !counting,
                    closed: closed,
                    onTap: counting && !byTaps ? _toggle : null,
                    middle: (room) => byTaps
                        ? TapMiddle(taps: _taps, total: people.length, width: room.shortestSide)
                        : NameMiddle(
                            seen: seen.length,
                            total: people.length,
                            room: room,
                            closed: closed,
                            left: [for (final entry in missing) entry.participant],
                          ),
                  ),
                ),
                if (byTaps && _taps > 0)
                  Center(
                    child: QuietButton(
                      label: 'Take one back',
                      icon: Icons.undo_rounded,
                      onPressed: () => _count(() => _taps--),
                    ),
                  ),
                if (!counting && missing.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  TrailRow(
                    icon: Protocol.calling.icon,
                    title: Protocol.calling.title,
                    detail: Protocol.calling.gist,
                    onTap: () => showProtocol(context, Protocol.calling),
                  ),
                  const SizedBox(height: 10),
                  QuietButton(
                    label: 'Count again',
                    icon: Icons.refresh_rounded,
                    expand: true,
                    onPressed: _restart,
                  ),
                  const SizedBox(height: 10),
                  TrailRow(
                    icon: Icons.logout_rounded,
                    title: 'Somebody has left the trek',
                    detail:
                        'Gone home, or to a doctor? Take their tick off on the roster, and '
                        'the count goes on without them.',
                    onTap: () => openRoster(context, ref, batch),
                  ),
                ],
                if (absent > 0 && counting && (!byTaps || _taps == 0))
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      '${absent == 1 ? '1 more has a seat and is' : '$absent more have a seat and are'} '
                      'not checked in. They are not counted.',
                      textAlign: TextAlign.center,
                      style: Type.small.soft(context),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _tap() {
    // One too many is worth knowing, ten are a phone in a pocket.
    if (_taps > ref.read(groupProvider(widget.batch.id)).length) return;
    Haptics.tick();
    _count(() => _taps++);
  }

  Widget _ways() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Segments<_Way>(
        options: const {_Way.names: 'By name', _Way.taps: 'Just count'},
        value: _way,
        onChanged: (way) => _count(() => _way = way),
      ),
      if (_brokenOff case final at?) ...[
        const SizedBox(height: 12),
        Text(
          'This is the count you began, last touched at ${Format.time(at)}.',
          style: Type.small.soft(context),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: QuietButton(label: 'Start over', icon: Icons.refresh_rounded, onPressed: _restart),
        ),
      ],
    ],
  );

  Widget _nameDock(List<Participant> people, int missing) => missing == 0
      ? SunButton(
          label: _everyone(people.length),
          icon: Icons.check_rounded,
          onPressed: () => _note({for (final person in people) person.id}),
        )
      : missing == people.length
      ? const QuietButton(label: 'Tap everyone you can see', expand: true, onPressed: null)
      : QuietButton(
          label: 'Finish with $missing missing',
          icon: Icons.person_search_rounded,
          danger: true,
          expand: true,
          onPressed: () => _note({..._seen}),
        );

  Widget _tapDock(List<Participant> people) => switch (_taps.compareTo(people.length)) {
    0 => SunButton(
      label: _everyone(people.length),
      icon: Icons.check_rounded,
      onPressed: () {
        _seen.addAll([for (final person in people) person.id]);
        _note({..._seen});
      },
    ),
    > 0 => QuietButton(
      label: 'Count again',
      icon: Icons.refresh_rounded,
      expand: true,
      onPressed: () => _count(() => _taps = 0),
    ),
    _ => QuietButton(
      label: _taps == 0 ? 'Tap once for each person' : 'Find out who is missing',
      expand: true,
      onPressed: _taps == 0 ? null : () => _count(() => _way = _Way.names),
    ),
  };

  /// [ended] is a call that nobody has to answer any more, [open] one that is
  /// out for somebody who is still missing. For those who are [uncalled] there is
  /// none yet.
  Widget _notedDock({
    required bool closed,
    required Incident? ended,
    required Incident? open,
    required List<Participant> uncalled,
  }) => closed
      ? ended != null
            ? SunButton(
                label: 'Close the call',
                icon: Icons.flag_rounded,
                onPressed: () => _callOff(ended),
              )
            : SunButton(label: 'Done', onPressed: () => leaveTool(context))
      : open != null && uncalled.isEmpty
      ? SunButton(
          label: 'Open the call',
          icon: Icons.emergency_rounded,
          onPressed: () => context.push(Routes.incident(open.id)),
        )
      : SunButton(
          label: 'Raise an incident',
          icon: Icons.emergency_rounded,
          danger: true,
          onPressed: () => _raise(uncalled),
        );

  static String _everyone(int count) => switch (count) {
    1 => 'They are here',
    2 => 'Both are here',
    _ => 'All $count are here',
  };

  String _last(DateTime now) {
    final counts = ref.watch(batchHeadcountsProvider(widget.batch.id));
    final last = counts.where((count) => count.id != _noted?.id).firstOrNull;
    if (last == null) return 'First count on this trek';
    final ago = Format.ago(last.at, now);
    final result = last.everyoneHere
        ? 'all ${last.total} there'
        : '${nameList(last.missing)} missing';
    // Once this count is noted, the older one must not read like its result.
    return _noted == null ? 'Last count $ago, $result' : 'The count before, $ago: $result';
  }
}

/// Makes one button of the whole ring, for two thumbs in turn. They overlap.
class _CountsTaps extends StatelessWidget {
  const _CountsTaps({required this.label, required this.onTap, required this.child, super.key});

  /// Null while the stones are to be tapped one by one.
  final String? label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => label == null
      ? child
      : Pressable(
          onTap: onTap,
          everyFinger: true,
          depth: .02,
          label: label,
          name: 'Count one more',
          child: child,
        );
}

class _Top extends StatelessWidget {
  const _Top({required this.said});

  final String said;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      RoundAction(
        icon: Icons.arrow_back_rounded,
        label: 'Back',
        onPressed: () => leaveTool(context),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text('Headcount', style: Type.heading.ink(context))),
            Text(said, style: Type.small.soft(context)),
          ],
        ),
      ),
    ],
  );
}
