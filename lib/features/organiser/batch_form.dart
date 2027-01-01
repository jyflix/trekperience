import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'access_card.dart';
import 'batch_calendar.dart';
import 'batch_draft.dart';
import 'batch_form_parts.dart';
import 'batch_preview.dart';
import 'departures.dart';
import 'leader_bench.dart';
import 'text_action.dart';

/// Everything there is to decide about a batch, once its trek is known.
class BatchForm extends ConsumerStatefulWidget {
  const BatchForm({
    required this.draft,
    required this.departure,
    required this.parts,
    required this.price,
    required this.meeting,
    required this.note,
    required this.clashOf,
    required this.problems,
    required this.onChanged,
    required this.onOtherTrek,
    super.key,
  });

  final BatchDraft draft;

  /// The batch being changed. Null for a new one.
  final Departure? departure;

  /// So that the page can go to whatever is missing.
  final Map<BatchField, GlobalKey> parts;
  final TextEditingController price, meeting, note;
  final String? Function(AppUser leader) clashOf;
  final Map<BatchField, String> problems;
  final ValueChanged<BatchDraft> onChanged;

  /// Null when the trek cannot change any more.
  final VoidCallback? onOtherTrek;

  @override
  ConsumerState<BatchForm> createState() => _BatchFormState();
}

class _BatchFormState extends ConsumerState<BatchForm> {
  late final DateTime _today = ref.read(todayProvider);
  late DateTime _month = _monthOf(widget.draft.start ?? firstGoodMonth(widget.draft.trek, _today));

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  DateTime get _firstMonth {
    final now = _monthOf(_today.plusDays(1));
    final start = widget.departure?.batch.start;
    return start != null && start.isBefore(now) ? _monthOf(start) : now;
  }

  void _set({
    DateTime? start,
    int? days,
    int? capacity,
    int? outside,
    int? Function()? price,
    String? meeting,
    String? reportAt,
    String? note,
    String? Function()? leaderId,
  }) {
    final d = widget.draft;
    widget.onChanged(
      BatchDraft(
        trek: d.trek,
        start: start ?? d.start,
        days: days ?? d.days,
        capacity: capacity ?? d.capacity,
        outside: outside ?? d.outside,
        priceInr: price == null ? d.priceInr : price(),
        meetingPoint: meeting ?? d.meetingPoint,
        reportAt: reportAt ?? d.reportAt,
        note: note ?? d.note,
        leaderId: leaderId == null ? d.leaderId : leaderId(),
      ),
    );
  }

  void _turn(int by) {
    final next = DateTime(_month.year, _month.month + by);
    final last = DateTime(_firstMonth.year, _firstMonth.month + MonthRail.months - 1);
    if (next.isBefore(_firstMonth) || next.isAfter(last)) return;
    Haptics.tick();
    setState(() => _month = next);
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft, trek = draft.trek;
    final booked = widget.departure?.heads ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _inset(
          BatchField.trek,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TrekLine(
                trek: trek,
                trailing: widget.onOtherTrek == null
                    ? null
                    : TextAction(label: 'Change', onTap: widget.onOtherTrek!),
              ),
              const SizedBox(height: 10),
              AccessCard(trek, key: ValueKey(trek.id), open: trek.isClosed),
              _Problem(widget.problems[BatchField.trek]),
            ],
          ),
        ),
        if (!trek.isClosed) ...[
          ..._when(draft),
          _inset(
            BatchField.seats,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Seats', padding: EdgeInsets.only(top: 38, bottom: 14)),
                SeatsPart(
                  capacity: draft.capacity,
                  outside: draft.outside,
                  booked: booked,
                  onCapacity: (n) => _set(capacity: n),
                  onOutside: (n) => _set(outside: n),
                ),
                if (booked > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${Format.plural(booked, 'seat is', 'seats are')} booked in the app.',
                    style: Type.small.soft(context),
                  ),
                ],
                _Problem(widget.problems[BatchField.seats]),
              ],
            ),
          ),
          _inset(BatchField.price, _pricePart(draft, booked)),
          ..._meetingPart(draft, booked),
          _inset(
            BatchField.leader,
            const SectionTitle('Leader', padding: EdgeInsets.only(top: 38, bottom: 12)),
          ),
          LeaderPicker(
            picked: draft.leaderId,
            clashOf: widget.clashOf,
            onPick: (id) => _set(leaderId: () => id),
          ),
          _inset(null, _Problem(widget.problems[BatchField.leader])),
          _inset(
            null,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle(
                  'What members will see',
                  padding: EdgeInsets.only(top: 38, bottom: 16),
                ),
                BatchPreview(draft, booked: booked, batchId: widget.departure?.batch.id),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _inset(BatchField? field, Widget child) => Padding(
    key: field == null ? null : widget.parts[field],
    padding: Space.pageOf(context),
    child: child,
  );

  List<Widget> _when(BatchDraft draft) {
    final trek = draft.trek;
    final c = context.palette;
    final kind = MonthKind.of(trek, _month.month);
    final name = Format.month(_month.month);
    final best = Format.monthList(trek.bestMonths);
    final (words, color) = switch (kind) {
      MonthKind.good => ('A good month for ${trek.name}.', c.inkSoft),
      MonthKind.between => (
        '$name is outside the best months, $best. A date can open, '
            'but say in the note what people should expect.',
        c.warn,
      ),
      MonthKind.shut => (
        '${trek.name} is closed or unsafe in $name, so no date can open. '
            'The best months are $best.',
        c.danger,
      ),
    };
    final start = draft.start, end = draft.end;
    final taken = [
      for (final batch in ref.watch(myBatchesProvider))
        if (batch.trekId == trek.id && !batch.isOver && batch.id != widget.departure?.batch.id)
          batch,
    ];
    final inSight = [
      for (final batch in taken)
        if (_monthOf(batch.start) == _month || _monthOf(batch.end) == _month)
          Format.range(batch.start, batch.end),
    ];
    return [
      _inset(
        BatchField.start,
        SectionTitle('$name ${_month.year}', padding: const EdgeInsets.only(top: 34, bottom: 12)),
      ),
      MonthRail(
        trek: trek,
        first: _firstMonth,
        shown: _month,
        onPick: (month) => setState(() => _month = month),
      ),
      _inset(
        null,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: Motion.quick,
              transitionBuilder: plainFade,
              layoutBuilder: (now, before) =>
                  Stack(alignment: Alignment.topLeft, children: [...before, ?now]),
              child: Text(
                words,
                key: ValueKey((trek.id, _month)),
                style: Type.small.copyWith(color: color),
              ),
            ),
            const SizedBox(height: 14),
            DaysGrid(
              trek: trek,
              month: _month,
              today: _today,
              start: start,
              days: draft.days,
              keep: widget.departure?.batch.start,
              taken: taken,
              onPick: (day) => _set(start: day),
              onTurn: _turn,
            ),
            if (inSight.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Underlined: you already go ${inSight.join(' and ')}.',
                style: Type.small.soft(context),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        start == null || end == null
                            ? 'Pick the first day'
                            : draft.days == 1
                            ? Format.day(start)
                            : '${Format.day(start)} to ${Format.day(end)}',
                        style: Type.bodyStrong.ink(context),
                      ),
                      Text(
                        draft.days == trek.days
                            ? Format.days(draft.days)
                            : '${Format.days(draft.days)}. The trek is planned for ${trek.days}.',
                        style: Type.small.soft(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CountStepper(
                  label: 'Days',
                  value: draft.days,
                  min: 1,
                  max: 30,
                  onChanged: (n) => _set(days: n),
                ),
              ],
            ),
            _Problem(widget.problems[BatchField.start]),
          ],
        ),
      ),
    ];
  }

  Widget _pricePart(BatchDraft draft, int booked) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle('Price', padding: EdgeInsets.only(top: 38, bottom: 12)),
      Entry(
        label: 'One seat, before GST',
        controller: widget.price,
        prefix: '₹',
        keyboard: TextInputType.number,
        formatters: const [RupeeFormatter()],
        error: widget.problems[BatchField.price],
        onChanged: (text) => _set(price: () => rupeesIn(text)),
      ),
      const SizedBox(height: 10),
      if (draft.priceInr != null) PriceWords(draft, today: _today),
      if (booked > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Whoever has booked already keeps the price they paid.',
            style: Type.small.soft(context),
          ),
        ),
    ],
  );

  List<Widget> _meetingPart(BatchDraft draft, int booked) => [
    _inset(
      BatchField.meeting,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Meeting', padding: EdgeInsets.only(top: 38, bottom: 12)),
          Entry(
            label: 'Where',
            controller: widget.meeting,
            hint: 'A place people can find on a map',
            error: widget.problems[BatchField.meeting],
            action: TextInputAction.done,
            formatters: [LengthLimitingTextInputFormatter(80)],
            onChanged: (text) => _set(meeting: text),
          ),
          const SizedBox(height: 18),
          Text('When', style: Type.smallStrong.ink(context)),
          const SizedBox(height: 8),
        ],
      ),
    ),
    ReportTimes(
      batch: draft.asBatch(_today),
      onChanged: (time) => _set(reportAt: time),
    ),
    _inset(
      null,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 18),
          Entry(
            label: 'Note',
            controller: widget.note,
            hint: 'Food, rucksacks, anything to know before booking',
            lines: 2,
            formatters: [LengthLimitingTextInputFormatter(240)],
            onChanged: (text) => _set(note: text),
          ),
          if (booked > 0) ...[
            const SizedBox(height: 10),
            Text(
              '${Format.plural(booked, 'person has', 'people have')} booked. They hear at once '
              'when the days, the time or the place change. When the days do, they may cancel '
              'for ${RefundPolicy.daysAfterMove} days and get everything back.',
              style: Type.small.soft(context),
            ),
          ],
        ],
      ),
    ),
  ];
}

/// What is wrong with the part above it, if anything.
class _Problem extends StatelessWidget {
  const _Problem(this.words);

  final String? words;

  @override
  Widget build(BuildContext context) => words == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Semantics(
            liveRegion: true,
            child: Text(words!, style: Type.small.tint(context.palette.danger)),
          ),
        );
}
