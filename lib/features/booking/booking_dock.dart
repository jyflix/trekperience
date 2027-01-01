import 'package:material_ui/material_ui.dart';

import '../../core/motion/confirm.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import 'grow.dart';

/// The foot of the booking flow: what it costs so far, and the way on. At the
/// last stop it turns into the slide that pays.
class BookingDock extends StatelessWidget {
  const BookingDock({
    required this.totalInr,
    required this.heads,
    required this.next,
    required this.onNext,
    required this.onFare,
    required this.paying,
    required this.onPay,
    super.key,
  });

  /// Null until there is a date to price.
  final int? totalInr;
  final int heads;

  /// What the button does.
  final String next;
  final VoidCallback? onNext;
  final VoidCallback onFare;

  /// Whether this is the last stop.
  final bool paying;
  final Future<bool> Function() onPay;

  @override
  Widget build(BuildContext context) => BottomDock(
    child: Grow(
      child: AnimatedSwitcher(
        duration: Motion.base,
        switchInCurve: const Interval(.4, 1, curve: Curves.easeOut),
        switchOutCurve: const Interval(.6, 1, curve: Curves.easeIn),
        child: paying
            ? _Pay(key: const ValueKey('pay'), totalInr: totalInr, onPay: onPay)
            : _Fare(
                key: const ValueKey('fare'),
                totalInr: totalInr,
                heads: heads,
                next: next,
                onNext: onNext,
                onFare: onFare,
              ),
      ),
    ),
  );
}

class _Pay extends StatelessWidget {
  const _Pay({required this.totalInr, required this.onPay, super.key});

  final int? totalInr;
  final Future<bool> Function() onPay;

  /// What the walker on the slide takes on the left, and the same on the right
  /// because the words stand in the middle.
  static const _walker = 68.0;
  static const _maxScale = 1.35;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final total = Format.inr(totalInr ?? 0);
      final full = 'Slide to pay $total';
      final words = TextPainter(
        text: TextSpan(text: full, style: Type.label),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _maxScale),
        textDirection: TextDirection.ltr,
      )..layout();
      final fits = words.width <= box.maxWidth - 2 * _walker;
      words.dispose();
      return Column(
        children: [
          Text(
            fits ? 'Demo payment. No money moves.' : '$total in all. Demo, no money moves.',
            textAlign: TextAlign.center,
            style: Type.smallStrong.soft(context),
          ),
          const SizedBox(height: 9),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxScale,
            child: SlideToConfirm(
              label: fits ? full : 'Slide to pay',
              doneLabel: 'Booked',
              enabled: totalInr != null,
              onConfirmed: onPay,
            ),
          ),
        ],
      );
    },
  );
}

class _Fare extends StatelessWidget {
  const _Fare({
    required this.totalInr,
    required this.heads,
    required this.next,
    required this.onNext,
    required this.onFare,
    super.key,
  });

  final int? totalInr;
  final int heads;
  final String next;
  final VoidCallback? onNext;
  final VoidCallback onFare;

  @override
  Widget build(BuildContext context) {
    final button = SunButton(label: next, onPressed: onNext);
    if (totalInr == null) return button;
    return LayoutBuilder(
      builder: (context, box) {
        // Side by side as long as both can be read.
        final tight = MediaQuery.textScalerOf(context).scale(16) > 20 || box.maxWidth < 290;
        return tight
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_fare(context, wide: true), const SizedBox(height: 4), button],
              )
            : Row(
                children: [
                  Expanded(flex: 5, child: _fare(context)),
                  const SizedBox(width: 14),
                  Expanded(flex: 6, child: button),
                ],
              );
      },
    );
  }

  /// The price, and what it holds. Opens the bill.
  Widget _fare(BuildContext context, {bool wide = false}) {
    final c = context.palette;
    final price = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: RollingNumber(
        totalInr!,
        prefix: '₹',
        from: 0,
        style: Type.figure(wide ? 21 : 25, weight: 700).copyWith(color: c.ink),
      ),
    );
    final about = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            heads > 1 ? (wide ? 'for $heads' : '$heads people, with GST') : 'With GST',
            style: Type.small.soft(context),
          ),
        ),
        Icon(Icons.expand_less_rounded, size: 19, color: c.inkSoft),
      ],
    );
    return Pressable(
      onTap: onFare,
      depth: .02,
      focusRadius: Corners.controlAll,
      label:
          '${Format.inr(totalInr!)} for ${Format.plural(heads, 'person', 'people')} with GST. '
          'Opens the bill.',
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: wide ? 46 : 54),
        child: wide
            ? Row(
                children: [
                  Flexible(child: price),
                  const SizedBox(width: 12),
                  about,
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [price, about],
              ),
      ),
    );
  }
}
