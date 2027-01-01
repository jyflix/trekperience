import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';

/// One step of the refund rule for a departure: cancel up to and including
/// [until] and [percent] comes back. [until] is null for the last step, which
/// has no end that is known.
typedef RefundStep = ({int percent, DateTime? until, int amountInr});

/// [RefundPolicy] as dates for a trip that starts on [start]. What applies
/// today comes first; what is over is left out. [freeUntil] is the last day to
/// leave with everything when the organiser has changed the days. While there is
/// [noOrganiser] everything comes back, and nobody can say until when.
List<RefundStep> refundSteps({
  required DateTime start,
  required DateTime today,
  required int totalInr,
  DateTime? freeUntil,
  bool noOrganiser = false,
}) {
  if (noOrganiser) return [(percent: 100, until: null, amountInr: totalInr)];
  final free = freeUntil != null && today.daysUntil(freeUntil) >= 0 ? freeUntil : null;
  // The rule takes over on the day after that.
  final from = free == null ? today : free.plusDays(1);
  return [
    if (free != null) (percent: 100, until: free, amountInr: totalInr),
    for (final band in RefundPolicy.bands)
      if (from.daysUntil(start) >= band.minDays || band.minDays == 0)
        (
          percent: band.percent,
          until: band.minDays == 0 ? null : start.plusDays(-band.minDays),
          amountInr: totalInr * band.percent ~/ 100,
        ),
  ];
}

/// [refundSteps] for [trip] as it stands today: for all of it, or for the part
/// of it that cost [totalInr].
List<RefundStep> refundStepsOf(WidgetRef ref, Trip trip, {int? totalInr}) => refundSteps(
  start: trip.batch.start,
  today: ref.watch(todayProvider),
  totalInr: totalInr ?? trip.booking.fare.total,
  freeUntil: trip.booking.moved?.freeUntil,
  noOrganiser: ref.watch(isLeftAloneProvider(trip.batch.id)),
);

/// The steps in a sentence or two, for what is true before anything is booked.
String refundWords(List<RefundStep> steps) {
  final now = steps.first;
  if (now.percent == 0) return 'It starts too soon for a refund. Nothing comes back if you cancel.';
  final last = steps.lastWhere((step) => step.percent > 0);
  final first =
      'Until ${Format.day(now.until!)} you get ${now.percent}% back, ${Format.inr(now.amountInr)}.';
  return last == now
      ? '$first After that, nothing.'
      : '$first It goes down in steps, and after ${Format.day(last.until!)} nothing comes back.';
}

/// The refund rule as a path that steps down towards the day of departure, with
/// a walker where the trip is today.
class RefundSlope extends StatelessWidget {
  const RefundSlope(this.steps, {this.inSheet = false, super.key});

  final List<RefundStep> steps;

  /// On a page it waits until it is scrolled into view. A sheet brings it into
  /// view without scrolling, so there it starts by itself.
  final bool inSheet;

  static const _tall = 104.0;

  Widget _picture(BuildContext context, double t) => CustomPaint(
    size: Size.infinite,
    painter: _SlopePainter(
      percents: [for (final step in steps) step.percent],
      t: t,
      c: context.palette,
      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: [
        for (final step in steps)
          step.until == null
              ? 'after that ${step.percent} percent'
              : 'until ${Format.date(step.until!)} ${step.percent} percent, '
                    '${Format.inr(step.amountInr)}',
      ].join('; '),
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: _tall,
            child: inSheet
                ? TweenAnimationBuilder(
                    tween: Tween(begin: Motion.reduced(context) ? 1.0 : 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 1700),
                    curve: const Interval(.2, 1, curve: Motion.cross),
                    builder: (context, t, _) => _picture(context, t),
                  )
                : Reveal(builder: _picture),
          ),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, step) in steps.indexed)
                Expanded(
                  child: Text(
                    step.until == null
                        ? (steps.length == 1 ? 'From today' : 'After that')
                        : 'until ${Format.range(step.until!, step.until!)}',
                    textAlign: TextAlign.center,
                    style: i == 0 ? Type.smallStrong.ink(context) : Type.small.soft(context),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlopePainter extends CustomPainter {
  const _SlopePainter({
    required this.percents,
    required this.t,
    required this.c,
    required this.scaler,
  });

  final List<int> percents;
  final double t;
  final Palette c;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width / percents.length;
    const head = 40.0;
    double level(int i) => size.height - 7 - percents[i] / 100 * (size.height - head - 7);

    // Flat most of the way, then a short drop to the next step.
    final top = Path()..moveTo(0, level(0));
    for (var i = 0; i < percents.length; i++) {
      final right = (i + 1) * wide;
      if (i == percents.length - 1) {
        top.lineTo(size.width, level(i));
      } else {
        final next = level(i + 1);
        top
          ..lineTo(right - wide * .13, level(i))
          ..cubicTo(right, level(i), right, next, right + wide * .13, next);
      }
    }
    final ground = Path.from(top)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final drawn = Rect.fromLTWH(0, -40, size.width * clamp01(t * 1.15), size.height + 80);
    canvas
      ..save()
      ..clipRect(drawn)
      ..drawPath(ground, Paint()..color = c.sunken)
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, wide, size.height))
      ..drawPath(ground, Paint()..color = c.sun)
      ..restore()
      ..drawPath(
        top,
        Paint()
          ..color = c.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();

    for (var i = 0; i < percents.length; i++) {
      final label = TextPainter(
        text: TextSpan(
          text: '${percents[i]}%',
          style: Type.figure(
            i == 0 ? 26 : 20,
            weight: 680,
          ).copyWith(color: i == 0 ? c.ink : c.inkSoft),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final shown = clamp01((t * percents.length - i) * 1.4);
      if (shown > 0) {
        final x = (i + .5) * wide - label.width / 2 + (i == 0 ? 12 : 0);
        canvas
          ..saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, shown))
          ..translate(0, (1 - shown) * 8);
        label.paint(canvas, Offset(x, level(i) - label.height - 6));
        canvas.restore();
      }
      label.dispose();
    }

    Landmarks.trekker(canvas, Light.at(9), Offset(wide * .5 - 24, level(0)), 30, t * 9);
  }

  @override
  bool shouldRepaint(_SlopePainter old) =>
      old.t != t || old.c != c || !listEquals(old.percents, percents);
}
