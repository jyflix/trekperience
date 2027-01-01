import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'compare_facts.dart' show Side;
import 'compare_ridge.dart';

/// The two treks at the top of the page. Folds into a bar that keeps both
/// names in view, in the order of the columns below.
class CompareHeader extends StatelessWidget {
  const CompareHeader({
    required this.a,
    required this.b,
    required this.turn,
    required this.onChoose,
    required this.onSwap,
    super.key,
  });

  final Trek? a, b;

  /// See [RidgeLine.turn].
  final Animation<double> turn;
  final ValueChanged<Side> onChoose;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
    pinned: true,
    delegate: _Delegate(
      this,
      top: MediaQuery.paddingOf(context).top,
      // Both names and the ridge need room, but not all of a small phone.
      open: math.max(
        MediaQuery.sizeOf(context).width < 350 ? 320 : 300,
        math.min(372, MediaQuery.sizeOf(context).height * .42),
      ),
      onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
    ),
  );
}

class _Delegate extends SliverPersistentHeaderDelegate {
  _Delegate(this.h, {required this.top, required this.open, required this.onBack});

  final CompareHeader h;
  final double top, open;
  final VoidCallback? onBack;

  static const _bar = 62.0, _button = 46.0;

  @override
  double get maxExtent => top + open;

  @override
  double get minExtent => top + _bar;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => LayoutBuilder(
    builder: (context, box) {
      final t = clamp01(shrink / (maxExtent - minExtent));
      final width = box.maxWidth, height = math.max(minExtent, maxExtent - shrink);
      final margin = Space.sideOf(context);
      final first = margin + (onBack == null ? 0.0 : _button + 8);
      final centre = Offset(
        lerp(width / 2, (first + width - margin) / 2, t),
        lerp(top + open * .52, top + _bar / 2, t),
      );
      // In the bar each name gets what the button leaves it.
      final inBar = centre.dx - _button / 2 - 4 - first;
      final inScene = width * .5 - 4;
      final room = lerp(inScene, inBar, t);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value:
            // The bar it folds into is dark.
            t > .5 ? TrailTheme.overScene : sceneBars(h.a?.scene ?? EmptyState.quiet),
        child: MediaQuery.withClampedTextScaling(
          // Carved as small as the phone is; the page below repeats it in full.
          maxScaleFactor: width < 350 ? 1.1 : 1.25,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(
                  child: SplitScene(
                    a: h.a,
                    b: h.b,
                    turn: h.turn,
                    centre: centre,
                    sceneHeight: maxExtent,
                    rise: shrink * .42,
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(color: const Color(0xFF101B24).withValues(alpha: .66 * t)),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: RidgeEdge.height,
                  child: RidgeEdge(open: 1 - t, seed: 5),
                ),
                Positioned(
                  left: lerp(margin, first, t),
                  width: room,
                  top: lerp(top + (onBack == null ? 14 : 66), top + 6, t),
                  child: _name(Side.a, t),
                ),
                Positioned(
                  right: margin,
                  width: room,
                  top: lerp(height - RidgeEdge.height - (width < 350 ? 80 : 72), top + 6, t),
                  child: _name(Side.b, t),
                ),
                if (h.a != null && h.b != null)
                  Positioned(
                    left: centre.dx - _button / 2,
                    top: centre.dy - _button / 2,
                    child: AnimatedBuilder(
                      animation: h.turn,
                      builder: (context, child) =>
                          Transform.rotate(angle: h.turn.value * math.pi, child: child),
                      child: RoundAction(
                        icon: Icons.swap_horiz_rounded,
                        label: 'Change sides',
                        onPressed: h.onSwap,
                      ),
                    ),
                  ),
                if (onBack case final back?)
                  Positioned(
                    left: margin,
                    top: top + 8,
                    child: RoundAction(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onPressed: back,
                      onScene: true,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _name(Side side, double t) => Align(
    alignment: Alignment.lerp(
      side == Side.a ? Alignment.topLeft : Alignment.topRight,
      Alignment.topCenter,
      t,
    )!,
    heightFactor: 1,
    child: _Plate(trek: side == Side.a ? h.a : h.b, closed: t, onTap: () => h.onChoose(side)),
  );

  @override
  bool shouldRebuild(_Delegate old) => true;
}

/// A trek's name, and the button that puts another in its place.
class _Plate extends ConsumerWidget {
  const _Plate({required this.trek, required this.closed, required this.onTap});

  final Trek? trek;

  /// 1 when the header has folded into a bar.
  final double closed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final trek = this.trek;
    final empty = trek == null;
    final ink = empty ? Color.lerp(c.surface, Colors.white, closed)! : Colors.white;
    final plate = empty ? c.ink : const Color(0x99101B24);
    return Pressable(
      onTap: onTap,
      label: empty ? 'Choose a trek' : '${trek.name}. Choose another',
      focusRadius: Corners.controlAll,
      child: AnimatedSwitcher(
        duration: Motion.base,
        transitionBuilder: plainFade,
        child: Container(
          key: ValueKey(trek?.id),
          constraints: const BoxConstraints(minHeight: 50),
          padding: EdgeInsets.symmetric(
            horizontal: lerp(13, 2, closed),
            vertical: lerp(8, 0, closed),
          ),
          decoration: BoxDecoration(
            color: plate.withValues(alpha: plate.a * (1 - closed)),
            borderRadius: Corners.controlAll,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (empty) ...[
                Icon(Icons.add_rounded, size: 20, color: ink),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TwoLines(
                      trek?.name ?? 'Choose a trek',
                      style: Type.heading.copyWith(
                        color: ink,
                        fontSize: lerp(empty ? 15 : 18, 14.5, closed),
                        height: 1.12,
                      ),
                    ),
                    if (trek != null && closed < .5)
                      Opacity(
                        opacity: clamp01(1 - closed * 2.4),
                        child: Text(
                          '${Format.days(trek.days)}, ${ref.altitude(trek.high.altitudeM)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Type.small.copyWith(color: ink),
                        ),
                      ),
                  ],
                ),
              ),
              // In the bar the letters need the room more.
              if (!empty && closed < 1)
                ClipRect(
                  child: Align(
                    alignment: Alignment.centerRight,
                    widthFactor: 1 - closed,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Icon(Icons.expand_more_rounded, size: 20, color: ink),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A whole name on at most two lines: the letters narrow, then shrink a
/// little, before anything is cut off.
class _TwoLines extends StatelessWidget {
  const _TwoLines(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = style.fontSize ?? 16;
      final ways = [
        style,
        for (final width in const [90.0, 78.0]) style.vary(width: width),
        style.vary(width: 75).copyWith(fontSize: size * .86),
      ];
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ways.firstWhere((way) => _fits(context, way, box.maxWidth), orElse: () => ways.last),
      );
    },
  );

  bool _fits(BuildContext context, TextStyle way, double room) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: way),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: room);
    final word = painter.minIntrinsicWidth;
    final fits = !painter.didExceedMaxLines && word <= room;
    painter.dispose();
    return fits;
  }
}
