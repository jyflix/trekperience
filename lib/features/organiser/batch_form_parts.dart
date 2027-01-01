import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/access_look.dart';
import '../../common/trek_picker.dart';
import '../../common/trek_stone.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/fares.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'batch_draft.dart';
import 'departures.dart';
import 'seat_stone.dart';

/// Which trek the date is for. The ones this company runs come first, then
/// whatever comes into season next.
class TrekChoice extends ConsumerWidget {
  const TrekChoice({required this.onPick, super.key});

  final ValueChanged<Trek> onPick;

  static const _atMost = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final today = ref.watch(todayProvider);
    final live = {for (final trek in ref.watch(liveTreksProvider)) trek.id: trek};
    // What is on now or closest to now is most likely to be wanted again.
    final batches = [...ref.watch(myBatchesProvider)]
      ..sort((a, b) => today.daysUntil(a.start).abs().compareTo(today.daysUntil(b.start).abs()));
    final run = <String>{
      for (final batch in batches) batch.trekId,
      for (final trek in live.values)
        if (me != null && trek.organiserId == me.id) trek.id,
    };
    final own = [for (final id in run) ?live[id]]..removeWhere((trek) => trek.isClosed);
    final soon = [
      for (final trek in live.values)
        if (!run.contains(trek.id) &&
            !trek.isClosed &&
            (trek.bestMonths.contains(today.month) ||
                trek.bestMonths.contains(today.month % 12 + 1)))
          trek,
    ];
    final offered = [...own, ...soon].take(math.max(_atMost, own.length)).toList();
    // So wide that a piece of the next one shows on every phone.
    final width = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(146);
    final height = width + 90;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: Space.pageOf(context),
          child: Text(
            own.isEmpty
                ? 'These are in season now or next month.'
                : 'The ones you have run come first.',
            style: Type.body.soft(context),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: Space.pageOf(context),
            itemCount: offered.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) => TrekStone(
              trek: offered[i],
              width: width,
              height: height,
              alive: false,
              canSave: false,
              note: switch (offered[i].access) {
                Access.restricted => Access.restricted.label,
                _ => 'Best ${Format.monthList(offered[i].bestMonths)}',
              },
              noteTone: switch (offered[i]) {
                final trek when trek.access == Access.restricted => accessLook(trek).tone,
                final trek when trek.bestMonths.contains(today.month) => Tone.sun,
                _ => Tone.plain,
              },
              onTap: () => onPick(offered[i]),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: Space.pageOf(context),
          child: QuietButton(
            label: 'Pick any other trek',
            icon: Icons.search_rounded,
            expand: true,
            onPressed: () async {
              final trek = await pickTrek(context, title: 'Which trek?');
              if (trek != null) onPick(trek);
            },
          ),
        ),
      ],
    );
  }
}

/// How many seats there are and how many of those are gone already. The stone
/// beside them takes a stroke for each.
class SeatsPart extends StatelessWidget {
  const SeatsPart({
    required this.capacity,
    required this.outside,
    required this.booked,
    required this.onCapacity,
    required this.onOutside,
    super.key,
  });

  final int capacity, outside, booked;
  final ValueChanged<int> onCapacity, onOutside;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, Widget stepper) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: Type.smallStrong.ink(context))),
        const SizedBox(height: 6),
        stepper,
      ],
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, right: 28),
          child: SeatStone(capacity: capacity, sold: outside + booked, outside: outside, width: 84),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              line(
                'Seats in all',
                CountStepper(
                  label: 'Seats in all',
                  value: capacity,
                  min: math.max(1, outside + booked),
                  max: 40,
                  onChanged: onCapacity,
                ),
              ),
              const SizedBox(height: 14),
              line(
                'Sold outside the app',
                CountStepper(
                  label: 'Sold outside the app',
                  value: outside,
                  max: math.max(0, capacity - booked),
                  onChanged: onOutside,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the price comes to for the people who pay it, and for the company.
class PriceWords extends StatelessWidget {
  const PriceWords(this.draft, {required this.today, super.key});

  final BatchDraft draft;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final batch = draft.asBatch(today);
    int each(int heads) => (fareFor(batch, heads: heads).total / heads).round();
    final here = math.max(0, draft.capacity - draft.outside);
    final rows = [
      ('One person, with ${Fare.gstPct}% GST', each(1)),
      if (here >= 4) ('Each of 4 or 5, ${Fare.groupDiscountPct(4)}% off', each(4)),
      if (here >= 6) ('Each of 6 or more, ${Fare.groupDiscountPct(6)}% off', each(6)),
    ];
    return Column(
      children: [
        for (final (i, (label, amount)) in rows.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: i == 0 ? Type.smallStrong.ink(context) : Type.small.soft(context),
                  ),
                ),
                const SizedBox(width: 12),
                RollingNumber(
                  amount,
                  prefix: '₹',
                  duration: Motion.settle,
                  style: i == 0
                      ? Type.figure(21).ink(context)
                      : Type.figure(16, weight: 560).soft(context),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Every half hour people could be asked to report at, from one edge of the
/// screen to the other.
class ReportTimes extends StatefulWidget {
  const ReportTimes({required this.batch, required this.onChanged, super.key});

  final Batch batch;
  final ValueChanged<String> onChanged;

  @override
  State<ReportTimes> createState() => _ReportTimesState();
}

class _ReportTimesState extends State<ReportTimes> {
  static const _wide = 94.0;

  late final List<String> _times = {
    for (var half = 8; half <= 40; half++)
      '${'${half ~/ 2}'.padLeft(2, '0')}:${half.isEven ? '00' : '30'}',
    // A time from elsewhere that falls between two halves.
    widget.batch.reportAt,
  }.toList()..sort();

  late final _scroll = ScrollController(
    initialScrollOffset: math.max(0, (_times.indexOf(widget.batch.reportAt) - 1) * _wide),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    padding: Space.pageOf(context),
    child: Row(
      children: [
        for (final time in _times)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PickChip(
              label: widget.batch.copyWith(reportAt: time).reportTime,
              picked: time == widget.batch.reportAt,
              onTap: () {
                Haptics.tick();
                widget.onChanged(time);
              },
            ),
          ),
      ],
    ),
  );
}

/// Groups digits the Indian way while they are typed: 1,25,000.
class RupeeFormatter extends TextInputFormatter {
  const RupeeFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
    if (digits.length > 7) return oldValue;
    final text = RollingNumber.group(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// "1,25,000" as a number, or null when there is none.
int? rupeesIn(String text) => int.tryParse(text.replaceAll(RegExp('[^0-9]'), ''));
