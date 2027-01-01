import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/headcounts.dart';
import '../../data/store/roster.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'batch_gate.dart';
import 'every_minute.dart';
import 'grow.dart';
import 'head_ring.dart';
import 'leader_batches.dart';
import 'missing_person.dart';
import 'protocol_sheet.dart';
import 'protocols.dart';
import 'raise_sheet.dart';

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
  final _scroll = ScrollController();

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
    count.everyoneHere ? Haptics.land() : Haptics.strike();
    setState(() => _noted = count);
    // What was noted stands at the top.
    Motion.reduced(context)
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Motion.settle, curve: Motion.cross);
  }

  void _toggle(Participant person) {
    Haptics.tick();
    setState(() {
      if (!_seen.remove(person.id)) _seen.add(person.id);
    });
  }

  /// Somebody turned up after all. Noted at once: the desk may be looking too.
  void _found(Participant person) {
    _seen.add(person.id);
    _note({..._seen});
  }

  void _restart() => setState(() {
    _noted = null;
    _seen.clear();
    _taps = 0;
  });

  void _raise(List<Participant> missing) => raiseIncident(
    context,
    batch: widget.batch,
    kind: IncidentKind.lost,
    people: missing,
    note: 'Not at the headcount at ${Format.time(_noted?.at ?? widget.now)}.',
  );

  @override
  Widget build(BuildContext context) {
    final batch = widget.batch, now = widget.now;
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

    return ScreenLight(
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: LayoutBuilder(
                  builder: (context, box) => ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(Space.gutter, 7, Space.gutter, 28),
                    children: [
                      _Top(said: _last(now)),
                      const SizedBox(height: 14),
                      Grow(
                        duration: Motion.settle,
                        child: counting
                            ? Segments<_Way>(
                                options: const {_Way.names: 'By name', _Way.taps: 'Just count'},
                                value: _way,
                                onChanged: (way) => setState(() => _way = way),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _Verdict(count: _noted!, missing: missing),
                                  for (final entry in missing)
                                    MissingPerson(
                                      entry: entry,
                                      now: now,
                                      named: missing.length > 1,
                                      onFound: () => _found(entry.participant),
                                    ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: byTaps ? _tap : null,
                        child: HeadRing(
                          key: ValueKey(byTaps),
                          people: people,
                          seen: seen,
                          // What is left over under the title and the switch.
                          height: box.maxHeight - 60 - 14 - 48 - 12 - 62,
                          numbered: byTaps,
                          gathered: !counting,
                          closed: closed,
                          onTap: counting && !byTaps ? _toggle : null,
                          middle: (room) => byTaps
                              ? _TapMiddle(
                                  taps: _taps,
                                  total: people.length,
                                  width: room.shortestSide,
                                  onTap: _tap,
                                )
                              : _NameMiddle(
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
                            onPressed: () => setState(() => _taps--),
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
                      ],
                      if (absent > 0 && counting && (!byTaps || _taps == 0))
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Text(
                            '${absent == 1 ? '1 more has' : '$absent more have'} a seat and never '
                            'checked in. They are not counted.',
                            textAlign: TextAlign.center,
                            style: Type.small.soft(context),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            BottomDock(
              child: counting
                  ? (byTaps ? _tapDock(people) : _nameDock(people, missing.length))
                  : _notedDock([for (final entry in missing) entry.participant]),
            ),
          ],
        ),
      ),
    );
  }

  void _tap() {
    // One too many is worth knowing, ten are a phone in a pocket.
    if (_taps > ref.read(groupProvider(widget.batch.id)).length) return;
    Haptics.tick();
    setState(() => _taps++);
  }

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
      onPressed: () => setState(() => _taps = 0),
    ),
    _ => QuietButton(
      label: _taps == 0 ? 'Tap once for each person' : 'Find out who is missing',
      expand: true,
      onPressed: _taps == 0 ? null : () => setState(() => _way = _Way.names),
    ),
  };

  Widget _notedDock(List<Participant> missing) => missing.isEmpty
      ? SunButton(label: 'Done', onPressed: () => Navigator.of(context).maybePop())
      : SunButton(
          label: 'Raise an incident',
          icon: Icons.emergency_rounded,
          danger: true,
          onPressed: () => _raise(missing),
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

class _Top extends StatelessWidget {
  const _Top({required this.said});

  final String said;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      RoundAction(
        icon: Icons.arrow_back_rounded,
        label: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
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

/// What was noted, in the place of the switch.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.count, required this.missing});

  final Headcount count;
  final List<RosterEntry> missing;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          missing.isEmpty
              ? 'Everyone is here'
              : '${nameList([for (final entry in missing) entry.participant.name.split(' ').first])}'
                    ' ${missing.length == 1 ? 'is' : 'are'} missing',
          style: Type.display.ink(context),
        ),
        const SizedBox(height: 4),
        Text(
          'Noted at ${Format.time(count.at)}. The safety desk sees it on this phone: nothing is '
          'sent in this demo.',
          style: Type.small.soft(context),
        ),
      ],
    ),
  );
}

/// How many have been seen, and towards the end who is still to come.
class _NameMiddle extends StatelessWidget {
  const _NameMiddle({
    required this.seen,
    required this.total,
    required this.room,
    required this.closed,
    required this.left,
  });

  final int seen, total;
  final Size room;
  final bool closed;
  final List<Participant> left;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // With large letters the stones themselves have to do.
    final isRoomy = MediaQuery.textScalerOf(context).scale(1) < 1.2;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: room.width, maxHeight: room.height),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (closed)
              Icon(Icons.check_rounded, size: 54, color: c.good)
            else
              RollingNumber(
                seen,
                style: Type.figure(84).copyWith(color: c.ink),
                semanticsLabel: '$seen of $total seen',
                duration: Motion.base,
              ),
            Text(
              closed ? 'All $total' : 'of $total seen',
              style: (closed ? Type.title : Type.heading).soft(context),
              textAlign: TextAlign.center,
            ),
            if (!closed && seen > 0 && left.length <= 2 && isRoomy) ...[
              const SizedBox(height: 10),
              Text(
                'Where ${left.length == 1 ? 'is' : 'are'} '
                '${nameList([for (final person in left) person.name.split(' ').first])}?',
                style: Type.bodyStrong.ink(context),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A button as large as the ring leaves room for. The whole ring counts too.
class _TapMiddle extends StatelessWidget {
  const _TapMiddle({
    required this.taps,
    required this.total,
    required this.width,
    required this.onTap,
  });

  final int taps, total;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final over = taps > total;
    return Pressable(
      onTap: onTap,
      depth: .06,
      label: 'Count one more. $taps of $total',
      focusRadius: BorderRadius.circular(width),
      child: Container(
        width: width,
        height: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: over ? c.dangerWash : c.sunken, shape: BoxShape.circle),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RollingNumber(
                  taps,
                  style: Type.figure(84).copyWith(color: over ? c.danger : c.ink),
                  duration: Motion.base,
                ),
                Text(
                  over ? 'But only $total\nchecked in' : 'of $total',
                  textAlign: TextAlign.center,
                  style: Type.heading.copyWith(color: over ? c.danger : c.inkSoft),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
