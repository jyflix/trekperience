import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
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
import 'grow.dart';
import 'leader_batches.dart';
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

  /// Just checked in while looking at who is missing. They stay until the paint
  /// on their stone is dry, and then leave the list.
  final _leaving = <String>{};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _toggle(RosterEntry entry) {
    final id = entry.participant.id, booking = entry.booking.id;
    final first = entry.participant.name.split(' ').first;
    final bookings = ref.read(bookingsProvider.notifier);
    final wasHere = entry.checkedIn;
    void arrive() => bookings.checkIn(booking, id);
    void leave() => bookings.undoCheckIn(booking, id);
    if (!attemptDo(context, wasHere ? leave : arrive)) return;
    Haptics.land();
    if (!wasHere && _show == _Show.away) setState(() => _leaving.add(id));
    showToast(
      context,
      wasHere ? '$first is not checked in any more' : '$first is here',
      icon: wasHere ? Icons.undo_rounded : Icons.check_rounded,
      action: 'Undo',
      onAction: () {
        if (!mounted) return;
        setState(() => _leaving.remove(id));
        attemptDo(context, wasHere ? arrive : leave);
      },
    );
  }

  List<RosterEntry> _matching(List<RosterEntry> roster) {
    final wanted = _query.text.trim().toLowerCase();
    bool found(RosterEntry entry) =>
        wanted.isEmpty ||
        entry.participant.name.toLowerCase().contains(wanted) ||
        entry.booking.code.toLowerCase().contains(wanted) ||
        entry.participant.phone.replaceAll(' ', '').contains(wanted.replaceAll(' ', ''));
    return [
      for (final entry in roster)
        if (found(entry) &&
            switch (_show) {
              _Show.everyone => true,
              _Show.away => !entry.checkedIn || _leaving.contains(entry.participant.id),
              _Show.watch => entry.latest?.needsAttention ?? false,
            })
          entry,
    ];
  }

  @override
  Widget build(BuildContext context) {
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
    final roster = ref.watch(rosterProvider(batch.id));
    final here = roster.where((entry) => entry.checkedIn).length;
    final flagged = batch.isOver
        ? 0
        : roster.where((entry) => entry.latest?.needsAttention ?? false).length;
    final daysAway = now.daysUntil(batch.start);
    final canTick = !batch.isOver && daysAway <= 0;
    final shown = _matching(roster);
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
        if (roster.isNotEmpty && !batch.isOver && daysAway <= 0) ...[
          _ShowPicker(
            options: {
              _Show.everyone: 'Everyone',
              _Show.away: 'Not here ${roster.length - here}',
              _Show.watch: 'To watch $flagged',
            },
            value: _show,
            onChanged: (show) => setState(() {
              _show = show;
              _leaving.clear();
            }),
          ),
          const SizedBox(height: 8),
        ],
        for (final entry in shown)
          RosterRow(
            key: ValueKey(entry.participant.id),
            entry: entry,
            now: now,
            showsHealth: !batch.isOver,
            leaving: _leaving.contains(entry.participant.id),
            onGone: () => setState(() => _leaving.remove(entry.participant.id)),
            onTick: canTick ? () => _toggle(entry) : null,
            onOpen: () => showPerson(context, batch.id, entry.participant.id),
          ),
        if (shown.isEmpty) _nothing(roster),
        if (batch.offlineSeats > 0 && _show != _Show.watch && !_searching)
          _Notice(
            '${Format.plural(batch.offlineSeats, 'more seat was', 'more seats were')} sold outside '
            'the app. Ask your organiser for those names, they are not on this list.',
          ),
      ],
    );
  }

  Widget _nothing(List<RosterEntry> roster) {
    final (title, message) = switch (_show) {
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

/// Which people to list. Three words side by side, or chips that wrap when the
/// letters are too large for that: the numbers in them must not be cut off.
class _ShowPicker extends StatelessWidget {
  const _ShowPicker({required this.options, required this.value, required this.onChanged});

  final Map<_Show, String> options;
  final _Show value;
  final ValueChanged<_Show> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth / MediaQuery.textScalerOf(context).scale(1) > 270
        ? Segments(options: options, value: value, onChanged: onChanged)
        : Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(key: show, value: label) in options.entries)
                PickChip(label: label, picked: show == value, onTap: () => onChanged(show)),
            ],
          ),
  );
}
