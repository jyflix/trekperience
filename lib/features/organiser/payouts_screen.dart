import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/type.dart';
import '../../core/ui/charts.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/revenue.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'batch_sheet.dart';
import 'payout_lines.dart';
import 'payout_row.dart';

/// What the batches bring in: what is on its way and when, and what has been
/// paid. An admin sees every company.
class PayoutsScreen extends ConsumerStatefulWidget {
  const PayoutsScreen({super.key});

  @override
  ConsumerState<PayoutsScreen> createState() => _PayoutsScreenState();
}

class _PayoutsScreenState extends ConsumerState<PayoutsScreen> {
  static const _shown = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(payoutLinesProvider);
    final now = ref.watch(clockProvider)();
    final isAdmin = ref.watch(currentUserProvider)?.role == Role.admin;
    if (lines.isEmpty) return _Empty(isAdmin: isAdmin);

    final coming = [
      for (final line in lines)
        if (!line.isPaid) line,
    ];
    final paid = [
      for (final line in lines)
        if (line.isPaid) line,
    ];
    final next = coming.firstOrNull;
    final months = payoutMonths(lines, now);

    Widget row(PayoutLine line) => PayoutRow(
      line: line,
      now: now,
      showCompany: isAdmin,
      onTap: () => showPayout(
        context,
        line,
        showCompany: isAdmin,
        onBatch: isAdmin ? null : () => showBatch(context, line.batch.id),
      ),
    );

    return TrailPage(
      title: 'Payouts',
      lede:
          'Money goes out $payoutAfterDays days after a batch is home. '
          'No real money moves in this demo.',
      children: Ascend.all([
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('On its way', style: Type.smallStrong.soft(context)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RollingNumber(
                  sumOf(coming),
                  prefix: '₹',
                  from: 0,
                  style: Type.figure(52).ink(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                next == null
                    ? 'Nothing is due. The next batch people book fills it again.'
                    : '${Format.inr(next.amountInr)} of it on ${Format.day(next.dueOn)}. '
                          '${Format.inr(sumOf(paid))} has been paid so far.',
                style: Type.body.soft(context),
              ),
            ],
          ),
        ),
        const SectionTitle('Month by month'),
        ColumnChart(
          height: 184,
          bars: [
            for (final (:month, :amountInr) in months)
              (
                label: Format.monthShort(month.month),
                value: amountInr.toDouble(),
                display: Format.inr(amountInr),
              ),
          ],
          highlight: months.indexWhere(
            (m) => m.month.year == now.year && m.month.month == now.month,
          ),
          semanticsLabel: [
            for (final (:month, :amountInr) in months)
              '${Format.month(month.month)}: ${Format.inr(amountInr)}',
          ].join(', '),
        ),
        const SizedBox(height: 8),
        Text(
          'By the day the money goes out, after refunds and without GST. Tap a month to read it.',
          style: Type.small.soft(context),
        ),
        if (coming.isNotEmpty) ...[
          SectionTitle('Coming up', padding: const EdgeInsets.only(top: 30, bottom: 4)),
          for (final line in coming) row(line),
        ],
        if (paid.isNotEmpty) ...[
          SectionTitle('Paid', padding: const EdgeInsets.only(top: 30, bottom: 4)),
          for (final line in _all ? paid : paid.take(_shown)) row(line),
          if (!_all && paid.length > _shown)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: QuietButton(
                label: 'Show all ${paid.length}',
                expand: true,
                onPressed: () => setState(() => _all = true),
              ),
            ),
        ],
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Payouts',
    children: [
      EmptyState(
        title: 'Nothing earned yet',
        message: isAdmin
            ? 'As soon as somebody books a batch, it shows up here.'
            : 'When people book one of your batches, you see here what you get and when: '
                  '$payoutAfterDays days after the group is home.',
        action: isAdmin ? null : 'Open a batch',
        onAction: isAdmin ? null : () => context.push(Routes.newBatch),
      ),
    ],
  );
}
