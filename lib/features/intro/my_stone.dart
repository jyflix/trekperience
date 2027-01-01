import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';

/// Your own milestone while it is being made: bare rock that takes your number
/// digit by digit, then the cap of an explorer and your initials.
class MyStone extends StatelessWidget {
  const MyStone({required this.digits, this.name, this.width = 104, super.key});

  final String digits;

  /// Null until we ask for it. From then on the stone is painted.
  final String? name;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final name = this.name;
    final initials = name == null || name.trim().isEmpty
        ? ''
        : AppUser(id: '', name: name, joined: DateTime(2027)).initials;
    return ExcludeSemantics(
      child: RoadStone(
        cap: Role.explorer.cap,
        unpainted: name == null,
        width: width,
        seed: 5,
        // Bare rock has no cap, so the number may start higher up.
        capShare: name == null ? .30 : .36,
        onCap: name != null
            ? null
            : Text(
                '+91',
                textScaler: TextScaler.noScaling,
                style: Type.figure(width * .23).copyWith(color: c.inkSoft),
              ),
        child: AnimatedSwitcher(
          duration: Motion.base,
          transitionBuilder: plainFade,
          child: name != null
              ? Text(
                  initials,
                  key: const ValueKey('initials'),
                  textScaler: TextScaler.noScaling,
                  style: Type.figure(width * .40).copyWith(color: StonePaint.ink),
                )
              : Column(
                  key: const ValueKey('number'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var line = 0; line < 2; line++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = line * 5; i < line * 5 + 5; i++)
                            _Digit(i < digits.length ? digits[i] : '', width: width),
                        ],
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A digit, or the small mark where one will go.
class _Digit extends StatelessWidget {
  const _Digit(this.digit, {required this.width});

  final String digit;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return SizedBox(
      width: width * .15,
      height: width * .28,
      child: AnimatedSwitcher(
        duration: Motion.base,
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: Center(
          key: ValueKey(digit),
          child: digit.isEmpty
              ? SizedBox.square(
                  dimension: width * .04,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.ink.withValues(alpha: .28),
                      shape: BoxShape.circle,
                    ),
                  ),
                )
              : Text(
                  digit,
                  textScaler: TextScaler.noScaling,
                  style: Type.figure(width * .27).copyWith(color: c.ink),
                ),
        ),
      ),
    );
  }
}
