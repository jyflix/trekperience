import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/scenery/light.dart';
import 'package:trekperience/core/scenery/scene.dart';
import 'package:trekperience/data/catalog/scenes.dart';

// Run with: flutter test test/shots/scenery_shot.dart
// Draws a contact sheet of every trek's scene to build/shots/scenery_sheet.png.
void main() {
  const scenes = Scenes.all;

  testWidgets('contact sheet', (tester) async {
    await tester.runAsync(() async {
      const cell = Size(300, 380);
      const scale = 1.0;
      const cols = 6;
      final rows = (scenes.length / cols).ceil();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)..scale(scale);
      var i = 0;
      final watch = Stopwatch();
      for (final e in scenes.entries) {
        final at = Offset((i % cols) * (cell.width + 8), (i ~/ cols) * (cell.height + 8));
        canvas
          ..save()
          ..translate(at.dx, at.dy)
          ..clipRect(Offset.zero & cell);
        watch.start();
        final scene = Scene(e.value, cell);
        watch.stop();
        scene.paint(
          canvas,
          SceneMoment(light: Light.at(e.value.hour, e.value.air), time: 3.2, trekker: .42),
        );
        canvas.restore();
        i++;
      }
      // ignore: avoid_print
      print('average build ${watch.elapsedMicroseconds / scenes.length / 1000} ms');
      final image = await recorder.endRecording().toImage(
        ((cell.width + 8) * cols * scale).round(),
        ((cell.height + 8) * rows * scale).round(),
      );
      final png = await image.toByteData(format: ImageByteFormat.png);
      File('build/shots/scenery_sheet.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
