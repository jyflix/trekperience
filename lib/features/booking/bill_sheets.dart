import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/expenses.dart';
import '../../domain/domain.dart';
import 'split_words.dart';

/// Asks what was paid, by whom and for whom, and adds it to [booking].
Future<void> showAddBill(BuildContext context, Booking booking) =>
    showTrailSheet<void>(context, title: 'Add a bill', builder: (_) => _BillForm(booking));

/// One bill with everybody's share of it, and the way to take it out again.
Future<void> showBill(
  BuildContext context,
  Booking booking,
  Expense bill, {
  required bool mayEdit,
}) {
  final names = Nicknames(booking.people);
  return showTrailSheet<void>(
    context,
    title: bill.isPayback
        ? '${names.start(bill.paidBy)} paid ${names.inside(bill.among.single)} back'
        : bill.title,
    builder: (_) => _BillDetail(bill: bill, names: names, mayEdit: mayEdit),
  );
}

class _BillForm extends ConsumerStatefulWidget {
  const _BillForm(this.booking);

  final Booking booking;

  @override
  ConsumerState<_BillForm> createState() => _BillFormState();
}

class _BillFormState extends ConsumerState<_BillForm> {
  final _amount = TextEditingController(), _title = TextEditingController();
  final _titleFocus = FocusNode();
  late final _names = Nicknames(widget.booking.people);
  late final _people = {for (final person in widget.booking.people) person.name};
  late String _payer = _names.you ?? _people.first;
  late final Set<String> _among = {..._people};
  bool _tried = false;

  /// What groups share on the way to a trailhead.
  static const _usual = ['Jeep', 'Food', 'Room', 'Tickets'];

  int get _rupees => int.tryParse(_amount.text) ?? 0;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _add() {
    setState(() => _tried = true);
    if (_rupees <= 0 || _title.text.trim().isEmpty || _among.isEmpty) return;
    final done = attemptDo(
      context,
      () => ref
          .read(expensesProvider.notifier)
          .add(
            groupId: widget.booking.id,
            title: _title.text,
            amountInr: _rupees,
            paidBy: _payer,
            among: [
              for (final name in _people)
                if (_among.contains(name)) name,
            ],
          ),
    );
    if (!done) return;
    Haptics.land();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final each = _among.isEmpty
        ? 'Pick at least one person.'
        : _rupees == 0
        ? 'Split evenly.'
        : _among.length == 1
        ? '${_names.start(_among.single)} ${_among.single == _names.you ? 'owe' : 'owes'} all of it.'
        : '${eachWords(_rupees, _among.length)}.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entry(
          label: 'How much?',
          controller: _amount,
          prefix: '₹',
          hint: 'Whole rupees',
          autofocus: true,
          keyboard: TextInputType.number,
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
          error: _tried && _rupees <= 0 ? 'Write what it cost.' : null,
          action: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _titleFocus.requestFocus(),
        ),
        const SizedBox(height: 16),
        Entry(
          label: 'What was it for?',
          controller: _title,
          focusNode: _titleFocus,
          hint: 'Jeep to the trailhead',
          error: _tried && _title.text.trim().isEmpty ? 'Give it a name.' : null,
          action: TextInputAction.done,
          formatters: [LengthLimitingTextInputFormatter(40)],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        _Chips([
          for (final word in _usual)
            PickChip(
              label: word,
              picked: _title.text == word,
              onTap: () => setState(() => _title.text = word),
            ),
        ]),
        const SizedBox(height: 20),
        Text('Who paid?', style: Type.smallStrong.ink(context)),
        const SizedBox(height: 8),
        _Chips([
          for (final name in _people)
            PickChip(
              label: _names.start(name),
              picked: _payer == name,
              onTap: () => setState(() => _payer = name),
            ),
        ]),
        const SizedBox(height: 20),
        Text('Who is it for?', style: Type.smallStrong.ink(context)),
        const SizedBox(height: 8),
        _Chips([
          for (final name in _people)
            PickChip(
              label: _names.start(name),
              icon: _among.contains(name) ? Icons.check_rounded : Icons.add_rounded,
              picked: _among.contains(name),
              onTap: () => setState(() {
                if (!_among.remove(name)) _among.add(name);
              }),
            ),
        ]),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            each,
            style: Type.small.copyWith(
              color: _among.isEmpty ? context.palette.danger : context.palette.inkSoft,
            ),
          ),
        ),
        const SizedBox(height: 20),
        SunButton(
          label: _rupees > 0 ? 'Add ${Format.inr(_rupees)}' : 'Add the bill',
          onPressed: _add,
        ),
      ],
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips(this.chips);

  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: chips);
}

class _BillDetail extends ConsumerWidget {
  const _BillDetail({required this.bill, required this.names, required this.mayEdit});

  final Expense bill;
  final Nicknames names;
  final bool mayEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final among = bill.among.toSet();
    final even = bill.amountInr % among.length == 0;
    final share = bill.amountInr / among.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(Format.inr(bill.amountInr), style: Type.figure(44, weight: 700).ink(context)),
        const SizedBox(height: 6),
        Text(
          bill.isPayback
              ? 'Marked on ${Format.day(bill.at)}, ${Format.time(bill.at)}.'
              : '${names.start(bill.paidBy)} paid. Added on ${Format.day(bill.at)}, '
                    '${Format.time(bill.at)}.',
          style: Type.body.soft(context),
        ),
        if (!bill.isPayback) ...[
          const SizedBox(height: 16),
          for (final name in among)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: MergeSemantics(
                child: Row(
                  children: [
                    Expanded(child: Text(names.start(name), style: Type.label.ink(context))),
                    const SizedBox(width: 12),
                    Text(
                      even ? Format.inr(share) : '₹${share.toStringAsFixed(2)}',
                      style: Type.figure(18, width: 84).ink(context),
                    ),
                  ],
                ),
              ),
            ),
          if (!even) ...[
            const SizedBox(height: 4),
            Text(
              'Paise are added up over all bills, then rounded.',
              style: Type.small.soft(context),
            ),
          ],
        ],
        if (mayEdit) ...[
          const SizedBox(height: 22),
          QuietButton(
            label: bill.isPayback ? 'It was not paid, take it out' : 'Delete this bill',
            icon: Icons.delete_outline_rounded,
            danger: true,
            expand: true,
            onPressed: () {
              if (attemptDo(context, () => ref.read(expensesProvider.notifier).remove(bill.id))) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ],
    );
  }
}
