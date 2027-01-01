import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';

/// What stays at the top of the season page. The wheel leaves its corners free,
/// so beside it there is only the way back. Once the wheel is [gone], the month
/// stands here with its arrows, and what scrolls by goes under the bar.
class SeasonBar extends StatelessWidget {
  const SeasonBar({required this.month, required this.gone, required this.onStep, super.key});

  final int month;
  final bool gone;
  final ValueChanged<int> onStep;

  /// Below the clock.
  static const double height = 60;

  @override
  Widget build(BuildContext context) {
    final ground = context.palette.ground;
    final top = MediaQuery.paddingOf(context).top;
    final side = Space.sideOf(context);
    return SizedBox(
      height: top + height,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top,
            child: ColoredBox(color: ground),
          ),
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !gone,
              child: ExcludeFocus(
                excluding: !gone,
                child: AnimatedOpacity(
                  opacity: gone ? 1 : 0,
                  duration: Motion.quick,
                  child: ColoredBox(
                    color: ground,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(side, top, side, 0),
                      child: _month(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (Navigator.of(context).canPop())
            Positioned(
              left: side,
              top: top + 7,
              child: RoundAction(
                icon: Icons.arrow_back_rounded,
                label: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _month(BuildContext context) => Row(
    children: [
      if (Navigator.of(context).canPop()) const SizedBox(width: 46 + 12),
      Expanded(
        child: Semantics(
          header: true,
          child: AnimatedSwitcher(
            duration: Motion.base,
            reverseDuration: Motion.quick,
            transitionBuilder: plainFade,
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
            child: FittedBox(
              key: ValueKey(month),
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(Format.month(month), style: Type.title.ink(context)),
            ),
          ),
        ),
      ),
      const SizedBox(width: 10),
      RoundAction(
        icon: Icons.chevron_left_rounded,
        label: 'Month before',
        onPressed: () => onStep(-1),
      ),
      const SizedBox(width: 8),
      RoundAction(
        icon: Icons.chevron_right_rounded,
        label: 'Month after',
        onPressed: () => onStep(1),
      ),
    ],
  );
}
