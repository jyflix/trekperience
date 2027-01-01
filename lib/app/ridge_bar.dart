import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/theme/palette.dart';
import '../core/theme/type.dart';
import 'tabs.dart';

/// The bottom bar. Its top edge is a ridge, and the summit stands over the tab
/// you are on with the sun behind it. Changing tabs walks the summit across:
/// the sun dips as it leaves and comes up where you arrive.
class RidgeBar extends StatefulWidget {
  const RidgeBar({
    required this.tabs,
    required this.index,
    required this.onTap,
    this.onHold,
    this.badges = const {},
    super.key,
  });

  final List<TabSpec> tabs;
  final int index;
  final ValueChanged<int> onTap;
  final ValueChanged<int>? onHold;

  /// Counts by tab path.
  final Map<String, int> badges;

  /// Height above the system inset, ridge included.
  static const double height = 84;

  /// How much of [height] is open sky above the bar's shoulder.
  static const double sky = 24;

  @override
  State<RidgeBar> createState() => _RidgeBarState();
}

class _RidgeBarState extends State<RidgeBar> with SingleTickerProviderStateMixin {
  /// The summit's position, in tabs.
  late final _at = AnimationController.unbounded(vsync: this, value: widget.index.toDouble());

  static final _stride = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 560),
    bounce: .14,
  );

  @override
  void didUpdateWidget(RidgeBar old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    final to = widget.index.toDouble();
    Motion.reduced(context)
        ? _at.value = to
        : _at.animateWith(SpringSimulation(_stride, _at.value, to, _at.velocity));
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final inset = MediaQuery.paddingOf(context).bottom;
    return CustomPaint(
      painter: _RidgePainter(_at, widget.tabs.length, c),
      child: Padding(
        padding: EdgeInsets.only(top: RidgeBar.sky, bottom: inset),
        child: SizedBox(
          height: RidgeBar.height - RidgeBar.sky,
          child: Row(
            children: [
              for (final (i, tab) in widget.tabs.indexed)
                Expanded(
                  child: _Tab(
                    tab: tab,
                    place: 'Tab ${i + 1} of ${widget.tabs.length}',
                    selected: i == widget.index,
                    badge: widget.badges[tab.path] ?? 0,
                    nearness: _at,
                    index: i,
                    onTap: () {
                      Haptics.tick();
                      widget.onTap(i);
                    },
                    onHold: widget.onHold == null ? null : () => widget.onHold!(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.tab,
    required this.place,
    required this.selected,
    required this.badge,
    required this.nearness,
    required this.index,
    required this.onTap,
    this.onHold,
  });

  final TabSpec tab;
  final String place;
  final bool selected;
  final int badge;
  final Animation<double> nearness;
  final int index;
  final VoidCallback onTap;
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '${tab.label}, $badge waiting' : tab.label,
      hint: place,
      onTap: onTap,
      onLongPress: onHold,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        onLongPress: onHold,
        containedInkWell: false,
        child: AnimatedBuilder(
          animation: nearness,
          builder: (context, _) {
            // 1 under the summit, 0 a whole tab away.
            final t = clamp01(1 - (nearness.value - index).abs());
            final tone = Color.lerp(c.inkSoft, c.ink, t)!;
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, -3 * t),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(t > .5 ? tab.activeIcon : tab.icon, size: 24 + 2 * t, color: tone),
                      if (badge > 0)
                        Positioned(
                          right: -9,
                          top: -5,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 18),
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: c.danger,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              badge > 99 ? '99' : '$badge',
                              textAlign: TextAlign.center,
                              textScaler: TextScaler.noScaling,
                              style: Type.caption.copyWith(
                                fontSize: 11,
                                color: c.night ? c.ground : Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tab.label,
                  maxLines: 1,
                  // The bar has a fixed height; a larger size gets larger
                  // labels up to where five of them still fit.
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                  style: Type.caption
                      .vary(weight: lerp(500, 720, t), width: lerp(92, 100, t))
                      .copyWith(color: tone, letterSpacing: 0),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RidgePainter extends CustomPainter {
  _RidgePainter(this.at, this.count, this.c) : super(repaint: at);

  final AnimationController at;
  final int count;
  final Palette c;

  static const _shoulder = RidgeBar.sky - 4;
  static const _rise = 19.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / count;
    final x = (at.value + .5) * cell;
    // Walking flattens the summit and drops the sun behind it.
    final haste = clamp01(at.velocity.abs() / 7);
    final rise = _rise * (1 - .45 * haste);

    final sun = Offset(x + 11, _shoulder - rise * .30 + 20 * haste);
    canvas
      ..drawCircle(
        sun,
        25,
        Paint()
          ..shader = RadialGradient(
            colors: [
              c.sun.withValues(alpha: c.night ? .34 : .42),
              c.sun.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: sun, radius: 25)),
      )
      ..drawCircle(sun, 10.5, Paint()..color = c.sun);

    final ridge = Path()..moveTo(0, _height(0, x, rise));
    for (var px = 3.0; px <= size.width + 3; px += 3) {
      ridge.lineTo(px, _height(px, x, rise));
    }
    final body = Path.from(ridge)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(body, Paint()..color = c.surface)
      ..drawPath(
        ridge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.round
          ..color = c.night ? const Color(0xFF33495A) : const Color(0xFFC6D1D8),
      );
  }

  /// The skyline: a pointed summit with one shoulder on its left, over a low
  /// range that stays put while the summit walks.
  static double _height(double px, double x, double rise) {
    final d = px - x;
    final slope = d < 0 ? 46.0 : 36.0;
    final summit = math.pow(math.max(0, 1 - d.abs() / slope), 1.28) * rise;
    final spur = math.pow(math.max(0, 1 - (d + 33).abs() / 17), 1.1) * rise * .24;
    final low =
        (math.sin(px * .061) * .5 +
            math.sin(px * .147 + 1.3) * .32 +
            math.sin(px * .31 + 2) * .18) *
        2.1;
    return _shoulder - summit - spur - low;
  }

  @override
  bool shouldRepaint(_RidgePainter old) => old.c != c || old.count != count;
}
