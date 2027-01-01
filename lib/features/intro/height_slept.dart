import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import 'ready_steps.dart';

/// The highest place someone has spent a night, chosen on the side of a
/// mountain: a tent is pitched as high as the thumb goes, and a village or
/// camp at about that height gives the number a meaning.
class HeightSlept extends ConsumerWidget {
  const HeightSlept({required this.metres, required this.onChanged, super.key});

  /// 0 when they have not said, or have only slept low.
  final int metres;
  final ValueChanged<int> onChanged;

  static const _top = 5500, _step = 100;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final feet = ref.feet;
    final near = placeNear(metres, ref.watch(liveTreksProvider));
    final note = switch (metres) {
      0 => 'Or you are not sure. Move the tent to change it.',
      _ when near != null => 'About as high as ${near.name}',
      _ => 'Nights count. Passes you only drove over do not.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What is the highest place you have slept?', style: Type.smallStrong.ink(context)),
        const SizedBox(height: 10),
        if (metres == 0)
          Text('In the plains', style: Type.figure(30).ink(context))
        else
          AltitudeFigure(metres, size: 30),
        const SizedBox(height: 4),
        Text(note, style: Type.small.soft(context)),
        ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: metres / _top),
            duration: Motion.reduced(context) ? Duration.zero : Motion.quick,
            builder: (_, at, _) =>
                CustomPaint(size: const Size(double.infinity, 64), painter: _SlopePainter(at, c)),
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: Colors.transparent,
            showValueIndicator: ShowValueIndicator.never,
          ),
          child: MergeSemantics(
            child: Semantics(
              label: 'Highest place you have slept',
              child: Slider(
                value: metres.clamp(0, _top).toDouble(),
                max: _top.toDouble(),
                divisions: _top ~/ _step,
                semanticFormatterCallback: (value) =>
                    value == 0 ? 'In the plains' : Format.altitude(value, feet: feet),
                onChanged: (value) {
                  final to = (value / _step).round() * _step;
                  if (to == metres) return;
                  if (to ~/ 500 != metres ~/ 500) Haptics.tick();
                  onChanged(to);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A mountain side from the plains to the snow, with the part below the tent
/// filled in.
class _SlopePainter extends CustomPainter {
  _SlopePainter(this.at, this.c);

  final double at;
  final Palette c;

  /// The thumb of the slider stops this far from its edges.
  static const _inset = 24.0;

  static double _rise(double u) =>
      .06 + .80 * math.pow(u, 1.25) + .035 * math.sin(u * 19) * (.3 + u) + .02 * math.sin(u * 41);

  @override
  void paint(Canvas canvas, Size size) {
    final run = size.width - _inset * 2;
    Offset spot(double u) =>
        Offset(_inset + run * u, size.height * (1 - _rise(math.max(0, u)) * .78) - 1);
    final side = Path()..moveTo(0, size.height);
    for (var i = 0; i <= 90; i++) {
      // The slope runs on past both ends of the slider.
      final p = spot((i / 90 * size.width - _inset) / run);
      side.lineTo(p.dx, p.dy);
    }
    side
      ..lineTo(size.width, size.height)
      ..close();
    final tent = spot(at);
    canvas
      ..save()
      ..clipPath(side)
      ..drawRect(Offset.zero & size, Paint()..color = c.sunken)
      ..drawRect(Rect.fromLTRB(0, 0, at == 0 ? 0 : tent.dx, size.height), Paint()..color = c.line)
      ..restore();

    const wide = 17.0, tall = 14.0;
    canvas
      ..drawPath(
        Path()
          ..moveTo(tent.dx, tent.dy - tall)
          ..lineTo(tent.dx + wide / 2, tent.dy + 1)
          ..lineTo(tent.dx - wide / 2, tent.dy + 1)
          ..close(),
        Paint()..color = c.sun,
      )
      ..drawPath(
        Path()
          ..moveTo(tent.dx, tent.dy - tall * .62)
          ..lineTo(tent.dx + wide * .15, tent.dy + 1)
          ..lineTo(tent.dx - wide * .15, tent.dy + 1)
          ..close(),
        Paint()..color = c.onSun,
      );
  }

  @override
  bool shouldRepaint(_SlopePainter old) => old.at != at || old.c != c;
}
