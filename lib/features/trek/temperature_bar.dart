import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';

/// Coldest to warmest on a scale shared with the bars around it.
class TemperatureBar extends StatelessWidget {
  const TemperatureBar({required this.minC, required this.maxC, required this.scale, super.key});

  final double minC;
  final double maxC;

  /// The coldest and the warmest of all the bars.
  final (double, double) scale;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final wide = scaler.scale(34);
    Widget end(double value, TextAlign align) => SizedBox(
      width: wide,
      child: Text(
        Format.degrees(value),
        style: Type.figure(17).ink(context),
        textAlign: align,
        textScaler: scaler,
        maxLines: 1,
        softWrap: false,
      ),
    );
    return Semantics(
      label: 'From ${Format.degrees(minC)} to ${Format.degrees(maxC)}',
      excludeSemantics: true,
      child: Row(
        children: [
          end(minC, TextAlign.left),
          Expanded(
            child: Reveal(
              duration: const Duration(milliseconds: 800),
              builder: (context, t) => CustomPaint(
                size: const Size(double.infinity, 9),
                painter: _BarPainter(minC, maxC, scale, t, context.palette),
              ),
            ),
          ),
          end(maxC, TextAlign.right),
        ],
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.minC, this.maxC, this.scale, this.t, this.c);

  final double minC;
  final double maxC;
  final (double, double) scale;
  final double t;
  final Palette c;

  /// Blue below freezing, yellow when a shirt will do, red when it is too hot
  /// to climb.
  Color _of(double value) => value < 12
      ? Color.lerp(c.info, c.sun, clamp01((value + 6) / 18))!
      : Color.lerp(c.sun, c.danger, clamp01((value - 24) / 16))!;

  @override
  void paint(Canvas canvas, Size size) {
    final (low, high) = scale;
    final span = math.max(1, high - low);
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = c.sunken);
    final mid = (minC + maxC) / 2;
    double x(double value) => (lerp(mid, value, t) - low) / span * size.width;
    final left = x(minC), right = math.max(x(maxC), left + size.height);
    final bar = Rect.fromLTRB(left, 0, right, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, r),
      Paint()..shader = LinearGradient(colors: [_of(minC), _of(mid), _of(maxC)]).createShader(bar),
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.minC != minC || old.maxC != maxC || old.scale != scale || old.t != t || old.c != c;
}
