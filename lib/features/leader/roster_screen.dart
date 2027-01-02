import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/paused_note.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/hold_still.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/roster.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'leader_batches.dart';
import 'paused_leader.dart';
import 'person_sheet.dart';
import 'roster_header.dart';
import 'roster_row.dart';

enum _Show { everyone, away, watch }

/// The people of a batch. Tap the stone beside a name to check them in, tap the
/// name for everything they told us.
class RosterScreen extends ConsumerStatefulWidget {
  const RosterScreen({super.key});

  @override
  ConsumerState<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends ConsumerState<RosterScreen> {
  final _query = TextEditingController();
  _Show _show = _Show.everyone;
  bool _searching = false;

  /// Just checked in while looking at who is missing. They stay for as long as
  /// somebody works down the list, for it would close up under every next tick,
  /// and then leave it together.
  final _leaving = <String>{};
  Timer? _pause;

  /// They are on their way out, and how often that has happened. The others move
  /// up then, and a thumb that is about to come down would tick the wrong one.
  bool _folding = false;
  int _folds = 0;

  @override
  void dispose() {
    _pause?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _leaveLater({required bool isLast}) {
    _pause?.cancel();
    // With nobody left to tick there is nothing to wait for.
    _pause = Timer(Duration(milliseconds: isLast ? 1500 : 6000), () {
      if (_leaving.isEmpty) return;
      setState(() {
        _folding = true;
        _folds++;
      });
      _pause = Timer(RosterRow.folds, () => setState(_stay));
    });
  }

  void _stay() {
    _pause?.cancel();
    _leaving.clear();
    _folding = false;
  }

  void _toggle(RosterEntry entry) {
    final id = entry.participant.id, booking = entry.booking.id;
    final first = entry.participant.name.split(' ').first;
    final wasHere = entry.checkedIn;
    void tick(BookingsNotifier bookings, {required bool here}) =>
        here ? bookings.checkIn(booking, id) : bookings.undoCheckIn(booking, id);
    if (!attemptDo(context, () => tick(ref.read(bookingsProvider.notifier), here: !wasHere))) {
      return;
    }
    Haptics.land();
    if (_show == _Show.away) {
      setState(() => wasHere ? _leaving.remove(id) : _leaving.add(id));
      final roster = ref.read(rosterProvider(entry.booking.batchId));
      _leaveLater(isLast: roster.every((entry) => entry.checkedIn));
    }
    showToast(
      context,
      wasHere ? '$first is not checked in any more' : '$first is here',
      icon: wasHere ? Icons.undo_rounded : Icons.check_rounded,
      action: 'Undo',
      onAction: undoing(context, (store) {
        if (mounted) setState(() => _leaving.remove(id));
        tick(store.read(bookingsProvider.notifier), here: wasHere);
      }),
    );
  }

  /// Another batch has other people, and perhaps none of the buttons that were
  /// pressed for this one.
  void _startOver() => setState(() {
    _show = _Show.everyone;
    _searching = false;
    _query.clear();
    _stay();
  });

  List<RosterEntry> _matching(List<RosterEntry> roster, _Show show) {
    final wanted = _query.text.trim().toLowerCase();
    bool found(RosterEntry entry) =>
        wanted.isEmpty ||
        entry.participant.name.toLowerCase().contains(wanted) ||
        entry.booking.code.toLowerCase().contains(wanted) ||
        entry.participant.phone.replaceAll(' ', '').contains(wanted.replaceAll(' ', ''));
    return [
      for (final entry in roster)
        if (found(entry) &&
            switch (show) {
              _Show.everyone => true,
              _Show.away => !entry.checkedIn || _leaving.contains(entry.participant.id),
              _Show.watch => entry.latest?.needsAttention ?? false,
            })
          entry,
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(shownBatchProvider.select((batch) => batch?.id), (_, _) => _startOver());
    final batch = ref.watch(shownBatchProvider);
    final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId));
    if (batch == null) {
      return const TabPage(
        title: 'Roster',
        children: [
          EmptyState(
            title: 'No batch yet',
            message:
                'When an organiser gives you a batch, the people on it are listed here with what '
                'they told us about themselves.',
          ),
        ],
      );
    }
    final now = ref.watch(clockProvider)();
    if (ref.watch(isPausedProvider)) {
      return TabPage(
        title: 'Roster',
        lede: '${trek?.name ?? 'This trek'}, ${Format.range(batch.start, batch.end)}',
        children: [
          const PausedNote(),
          if (!batch.isOver) HandOver(batch, now: now),
        ],
      );
    }
    final roster = ref.watch(rosterProvider(batch.id));
    final here = roster.where((entry) => entry.checkedIn).length;
    final flagged = batch.isOver
        ? 0
        : roster.where((entry) => entry.latest?.needsAttention ?? false).length;
    final daysAway = now.daysUntil(batch.start);
    final canTick = !batch.isOver && daysAway <= 0;
    // Without the buttons there is no way back from what they chose.
    final canPick = roster.isNotEmpty && canTick;
    final show = canPick ? _show : _Show.everyone;
    final shown = _matching(roster, show);
    final closed = closedBecause(batch);
    return TabPage(
      header: RosterHeader(
        batch: batch,
        trekName: trek?.name ?? 'This trek',
        here: here,
        total: roster.length,
        searching: _searching,
        onSearch: roster.length < 2
            ? null
            : () => setState(() {
                _searching = !_searching;
                _query.clear();
              }),
      ),
      children: [
        Grow(
          child: _searching
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Entry(
                    label: '',
                    hint: 'Name, phone or booking code',
                    controller: _query,
                    autofocus: true,
                    keyboard: TextInputType.visiblePassword,
                    onChanged: (_) => setState(() {}),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        if (closed != null)
          _Notice(closed)
        else if (daysAway > 0)
          _Notice('You can check people in from ${Format.day(batch.start)}.')
        else if (here < roster.length) ...[
          SunButton(
            label: 'Scan passes',
            icon: Icons.qr_code_scanner_rounded,
            onPressed: () => context.push(Routes.scan),
          ),
          const SizedBox(height: 14),
        ],
        if (canPick) ...[
          Segments(
            options: {
              _Show.everyone: 'Everyone',
              _Show.away: 'Not here ${roster.length - here}',
              _Show.watch: 'To watch $flagged',
            },
            value: _show,
            onChanged: (show) => setState(() {
              _show = show;
              _stay();
            }),
          ),
          const SizedBox(height: 8),
        ],
        HoldStill(
          of: _folds,
          moment: const Duration(milliseconds: 650),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in shown)
                RosterRow(
                  key: ValueKey(entry.participant.id),
                  entry: entry,
                  now: now,
                  showsHealth: !batch.isOver,
                  leaving: _folding && _leaving.contains(entry.participant.id),
                  onTick: canTick ? () => _toggle(entry) : null,
                  onOpen: () => showPerson(context, batch.id, entry.participant.id),
                ),
            ],
          ),
        ),
        if (shown.isEmpty) _nothing(roster, show),
        if (batch.offlineSeats > 0 && show != _Show.watch && !_searching)
          _Notice(
            '${Format.plural(batch.offlineSeats, 'more seat was', 'more seats were')} sold outside '
            'the app. Ask your organiser for those names, they are not on this list.',
          ),
      ],
    );
  }

  Widget _nothing(List<RosterEntry> roster, _Show show) {
    final (title, message) = switch (show) {
      _ when roster.isEmpty => (
        'Nobody has booked yet',
        'Everyone who books in the app appears here at once.',
      ),
      _ when _query.text.trim().isNotEmpty => (
        'Nobody by that name',
        'Try part of a name, a phone number or a code such as TRK-7KQ2M.',
      ),
      _Show.away => ('Everyone is here', 'All ${roster.length} are checked in.'),
      _ => ('Nobody to watch', 'No check so far asks for a second look.'),
    };
    return EmptyState(title: title, message: message);
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 16),
    child: DecoratedBox(
      decoration: BoxDecoration(color: context.palette.sunken, borderRadius: Corners.controlAll),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(text, style: Type.small.ink(context)),
      ),
    ),
  );
}
