import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/features/admin/dak_runner.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('runner', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 420));
    await tester.pumpWidget(CustomPaint(size: const Size(900, 420), painter: _P()));
    await shoot(tester, 'admin_probe_runner');
  });
}

class _P extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFBFD3DC));
    for (var i = 0; i < 6; i++) {
      canvas
        ..save()
        ..translate(90.0 + i * 145, 210);
      paintDakRunner(canvas, turns: i / 6, size: 170);
      canvas.restore();
    }
    for (var i = 0; i < 6; i++) {
      canvas
        ..save()
        ..translate(90.0 + i * 100, 330);
      paintDakRunner(canvas, turns: i / 6, size: 54);
      canvas.restore();
    }
    canvas
      ..save()
      ..translate(780, 330);
    paintLetter(canvas, width: 70);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_P old) => false;
}
