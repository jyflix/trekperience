import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// A QR code, always dark on white with the quiet zone the standard asks for,
/// whatever the theme: a reader needs the contrast and the empty margin.
class PassQr extends StatelessWidget {
  const PassQr(this.text, {required this.size, this.label, super.key});

  /// What the code says.
  final String text;

  /// Width of the white plate.
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label ?? 'QR code for the leader to scan',
    child: RepaintBoundary(
      child: CustomPaint(size: Size.square(size), painter: QrPainter(QrModules.of(text))),
    ),
  );
}

/// The squares of a code. Working them out takes a while, so each is kept.
class QrModules {
  QrModules._(this.image);

  factory QrModules.of(String text) {
    if (_made[text] case final known?) return known;
    if (_made.length > 7) _made.clear();
    return _made[text] = QrModules._(QrImage(QrCode(payload: QrPayload.fromString(text))));
  }

  static final _made = <String, QrModules>{};

  final QrImage image;

  /// Modules along one side, without the quiet zone.
  int get side => image.moduleCount;

  /// Empty modules the standard wants on every side.
  static const quiet = 4;

  bool isDark(int row, int column) => image.isDark(row, column);
}

class QrPainter extends CustomPainter {
  const QrPainter(this.modules);

  final QrModules modules;

  static const ink = Color(0xFF0B161E);
  static const paper = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      Paint()..color = paper,
    );
    final side = modules.side;
    final step = size.width / (side + QrModules.quiet * 2);
    final squares = Path();
    for (var row = 0; row < side; row++) {
      for (var column = 0; column < side; column++) {
        if (!modules.isDark(row, column)) continue;
        // Runs are drawn as one bar, so that no hairline shows between squares.
        var end = column + 1;
        while (end < side && modules.isDark(row, end)) {
          end++;
        }
        squares.addRect(
          Rect.fromLTRB(
            (QrModules.quiet + column) * step,
            (QrModules.quiet + row) * step,
            (QrModules.quiet + end) * step,
            (QrModules.quiet + row + 1) * step + .25,
          ),
        );
        column = end;
      }
    }
    canvas.drawPath(squares, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(QrPainter old) => old.modules != modules;
}
