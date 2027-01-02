import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';

/// 112, painted across the top of the page like a road sign. All of it is one
/// button, because gloves and cold fingers do not hit small ones.
class CallSign extends StatelessWidget {
  const CallSign({super.key});

  /// How far the page moves before nothing of the sign is left.
  static double travel(BuildContext context) => _open(context) - _bar;

  static const _bar = 62.0;

  static const _invitation = 'Tap to call, anywhere in India';
  static const _reaches = 'Police, fire, ambulance and disaster response, day and night.';

  /// The digits get what a hand needs, the words whatever they take.
  static double _open(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width - Space.sideOf(context) * 2;
    double heightOf(String text, TextStyle style) {
      final words = TextPainter(
        text: TextSpan(text: text, style: style.asThePhoneHasIt(context)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width);
      final height = words.height;
      words.dispose();
      return height;
    }

    return _bar +
        142 +
        heightOf(_invitation, Type.title) +
        heightOf(_reaches, Type.body) +
        RidgeEdge.height +
        20;
  }

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SignDelegate(
        open: _open(context),
        top: MediaQuery.paddingOf(context).top,
        c: context.palette,
        onBack: navigator.canPop() ? navigator.maybePop : null,
      ),
    );
  }
}

class _SignDelegate extends SliverPersistentHeaderDelegate {
  _SignDelegate({required this.open, required this.top, required this.c, required this.onBack});

  final double open;
  final double top;
  final Palette c;
  final VoidCallback? onBack;

  @override
  double get maxExtent => open + top;

  @override
  double get minExtent => CallSign._bar + top;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    // The paint stays until the sign has nearly gone, then the bar is a bar.
    final gone = clamp01((t - .88) / .12);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: TrailTheme.bars(gone < .5 ? Palette.day : c),
      child: Material(
        color: Color.lerp(c.sun, c.ground, gone),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: top + CallSign._bar - shrink,
              bottom: 0,
              child: IgnorePointer(
                ignoring: t > .8,
                child: ExcludeSemantics(
                  excluding: t > .8,
                  child: Opacity(opacity: 1 - gone, child: const _Sign()),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              height: RidgeEdge.height,
              child: RidgeEdge(open: 1 - t, seed: 4),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: top + CallSign._bar,
              child: ColoredBox(
                color: Color.lerp(c.sun, c.ground, gone)!,
                child: Padding(
                  padding: Space.pageOf(context).copyWith(top: top),
                  child: Row(
                    children: [
                      if (onBack != null) ...[
                        RoundAction(
                          icon: Icons.arrow_back_rounded,
                          label: 'Back',
                          onScene: gone < .5,
                          onPressed: onBack,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Helplines',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Type.title.copyWith(color: Color.lerp(c.onSun, c.ink, gone)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // It also follows the width of the page, which only its own build asks for.
  @override
  bool shouldRebuild(_SignDelegate old) => true;
}

class _Sign extends StatelessWidget {
  const _Sign();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: () => Outside.call(context, '112'),
      depth: .02,
      label: 'Call 112. Police, fire, ambulance and disaster response, anywhere in India',
      focusRadius: BorderRadius.zero,
      child: Padding(
        padding: Space.pageOf(context).copyWith(top: 4, bottom: RidgeEdge.height + 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '112',
                        textScaler: TextScaler.noScaling,
                        style: Type.figure(
                          170,
                          weight: 780,
                          width: 92,
                        ).copyWith(color: c.onSun, height: .92),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: CallRings.hand * 2 + 24,
                    child: Center(
                      child: CallRings(
                        color: c.onSun,
                        child: Container(
                          width: CallRings.hand * 2,
                          height: CallRings.hand * 2,
                          decoration: BoxDecoration(color: c.onSun, shape: BoxShape.circle),
                          child: Icon(Icons.call_rounded, size: 46, color: c.sun),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(CallSign._invitation, style: Type.title.copyWith(color: c.onSun)),
            const SizedBox(height: 4),
            Text(CallSign._reaches, style: Type.body.copyWith(color: c.onSun)),
          ],
        ),
      ),
    );
  }
}

/// A call going out: height lines that widen from the handset, the way a
/// shout travels over a hillside.
class CallRings extends StatefulWidget {
  const CallRings({required this.color, required this.child, super.key});

  final Color color;
  final Widget child;

  /// Radius of the handset the rings start from.
  static const double hand = 44;

  @override
  State<CallRings> createState() => _CallRingsState();
}

class _CallRingsState extends State<CallRings> with SingleTickerProviderStateMixin {
  late final _out = AnimationController(vsync: this, duration: const Duration(seconds: 7));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _out.stop() : _out.repeat();
  }

  @override
  void dispose() {
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _RingsPainter(_out, widget.color), child: widget.child),
  );
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.out, this.color) : super(repaint: out);

  final Animation<double> out;
  final Color color;

  static const _rings = 5;
  static const _steps = 72;

  @override
  void paint(Canvas canvas, Size size) {
    final from = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (var i = 0; i < _rings; i++) {
      final t = (out.value + i / _rings) % 1;
      final radius = CallRings.hand + 8 + 300 * t;
      pen.color = color.withValues(alpha: .30 * math.pow(1 - t, 1.4) * clamp01(t * 8));
      final line = Path();
      for (var step = 0; step <= _steps; step++) {
        final a = step / _steps * math.pi * 2;
        // Rounder near the phone, more like a hill further out.
        final bend = 1 + t * .16 * (math.sin(a * 3 + 1.2) + .6 * math.sin(a * 5 - .4));
        final at = from + Offset(math.cos(a), math.sin(a)) * radius * bend;
        step == 0 ? line.moveTo(at.dx, at.dy) : line.lineTo(at.dx, at.dy);
      }
      canvas.drawPath(line, pen);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.color != color;
}

/// 112 again, where the thumb is. It rises as the sign at the top goes away,
/// so there is never a moment without it.
class CallDock extends StatelessWidget {
  const CallDock({required this.page, this.stays = false, super.key});

  final ScrollController page;

  /// Whether it is there wherever the page is.
  final bool stays;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: page,
    builder: (context, dock) {
      final travel = CallSign.travel(context);
      final moved = page.hasClients && page.position.hasPixels ? page.offset : 0.0;
      var up = stays ? 1.0 : clamp01((moved / travel - .55) / .45);
      if (Motion.reduced(context)) up = up.roundToDouble();
      if (up == 0) return const SizedBox.shrink();
      return FractionalTranslation(
        translation: Offset(0, 1 - Motion.ascend.transform(up)),
        child: dock,
      );
    },
    child: BottomDock(
      child: SunButton(
        label: 'Call 112',
        icon: Icons.call_rounded,
        onPressed: () => Outside.call(context, '112'),
      ),
    ),
  );
}
