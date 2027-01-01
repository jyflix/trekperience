import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'payout_lines.dart';

/// One batch's money. While it is on its way, a road under it shows how far:
/// the group leaves, comes home, and three days later the money goes out.
class PayoutRow extends StatelessWidget {
  const PayoutRow({
    required this.line,
    required this.now,
    required this.showCompany,
    required this.onTap,
    super.key,
  });

  final PayoutLine line;
  final DateTime now;

  /// For the admin, who pays more than one.
  final bool showCompany;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final batch = line.batch;
    final days = now.daysUntil(line.dueOn);
    final when = line.isPaid
        ? 'Paid on ${Format.date(line.dueOn)}'
        : 'Goes out ${days == 0 ? 'today' : 'on ${Format.day(line.dueOn)}, ${whenInWords(days)}'}';
    return Pressable(
      onTap: onTap,
      depth: .012,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              children: [
                Text(line.trekName, style: Type.bodyStrong.ink(context)),
                Text(
                  Format.inr(line.amountInr),
                  style: Type.figure(21)
                      .copyWith(color: line.isPaid ? context.palette.inkSoft : context.palette.ink),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [if (showCompany) line.company, Format.range(batch.start, batch.end)].join(', '),
              style: Type.small.soft(context),
            ),
            if (!line.isPaid) ...[
              const SizedBox(height: 11),
              ExcludeSemantics(
                child: SizedBox(
                  height: 18,
                  child: Reveal(
                    builder: (context, t) =>
                        CustomPaint(painter: _MoneyRoad(line.progressOn(now) * t, context.palette)),
                  ),
                ),
              ),
              const SizedBox(height: 5),
            ],
            Text(when, style: (line.isPaid ? Type.small : Type.smallStrong).soft(context)),
          ],
        ),
      ),
    );
  }
}

class _MoneyRoad extends CustomPainter {
  const _MoneyRoad(this.at, this.c);

  /// 0 leaves, 1 home, 2 paid.
  final double at;
  final Palette c;

  /// The days after the walk are fewer, so their stretch is shorter.
  static const _home = .68;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, from = 7.0, to = size.width - 9;
    double x(double at) =>
        from + (to - from) * (at <= 1 ? at * _home : _home + (at - 1) * (1 - _home));
    final road = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = c.line;
    canvas
      ..drawLine(Offset(from, y), Offset(to, y), road)
      ..drawLine(Offset(from, y), Offset(x(at), y), road..color = c.sun);
    for (final stop in const [0.0, 1.0]) {
      final spot = Offset(x(stop), y);
      final reached = clamp01((at - stop) * 12 + (stop == 0 && at > 0 ? 1 : 0));
      canvas
        ..drawCircle(spot, 6, Paint()..color = Color.lerp(c.inkFaint, c.sun, reached)!)
        ..drawCircle(spot, 3, Paint()..color = c.ground);
    }
    // The coin at the end of it.
    canvas
      ..drawCircle(Offset(to, y), 9, Paint()..color = at >= 2 ? c.sun : c.ink)
      ..drawCircle(Offset(to, y), 7, Paint()..color = at >= 2 ? c.sun : c.ground);
    final rupee = TextPainter(
      text: TextSpan(
        text: '₹',
        style: Type.caption.copyWith(fontSize: 10, height: 1, color: at >= 2 ? c.onSun : c.ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    rupee
      ..paint(canvas, Offset(to - rupee.width / 2, y - rupee.height / 2))
      ..dispose();
  }

  @override
  bool shouldRepaint(_MoneyRoad old) => old.at != at || old.c != c;
}

/// How an amount comes about, line by line.
Future<void> showPayout(
  BuildContext context,
  PayoutLine line, {
  required bool showCompany,
  VoidCallback? onBatch,
}) => showTrailSheet<void>(
  context,
  title: line.trekName,
  builder: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        [
          if (showCompany) line.company,
          Format.range(line.batch.start, line.batch.end),
          line.isPaid
              ? 'paid on ${Format.date(line.dueOn)}'
              : 'goes out on ${Format.day(line.dueOn)}',
        ].join(', '),
        style: Type.body.soft(sheet),
      ),
      const SizedBox(height: 16),
      _Sum(
        '${Format.plural(line.people, 'person', 'people')} booked',
        line.amountInr - line.keptInr,
      ),
      if (line.keptInr > 0) _Sum('Kept from cancelled bookings', line.keptInr),
      const Divider(height: 22),
      _Sum(showCompany ? 'To the organiser' : 'To you', line.amountInr, strong: true),
      const SizedBox(height: 16),
      Text(
        [
          if (line.gstInr > 0)
            'Members paid ${Format.inr(line.gstInr)} of GST on top, which goes to the government.',
          if (line.refundedInr > 0)
            '${Format.inr(line.refundedInr)} went back to people who cancelled.',
          if (line.batch.offlineSeats > 0) 'Seats sold outside the app are not in here.',
        ].join(' '),
        style: Type.small.soft(sheet),
      ),
      if (onBatch != null) ...[
        const SizedBox(height: 20),
        QuietButton(
          label: 'See the batch',
          icon: Icons.groups_outlined,
          expand: true,
          onPressed: () {
            Navigator.of(sheet).pop();
            onBatch();
          },
        ),
      ],
    ],
  ),
);

class _Sum extends StatelessWidget {
  const _Sum(this.words, this.amountInr, {this.strong = false});

  final String words;
  final int amountInr;
  final bool strong;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(words, style: (strong ? Type.bodyStrong : Type.body).ink(context))),
          const SizedBox(width: 12),
          Text(Format.inr(amountInr), style: Type.figure(strong ? 24 : 19).ink(context)),
        ],
      ),
    ),
  );
}
