import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the real fonts. Without this, tests draw every glyph as a box.
Future<void> loadFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final name = (family['family'] as String).split('/').last;
    for (final n in {family['family'] as String, name}) {
      final loader = FontLoader(n);
      for (final f in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
        loader.addFont(rootBundle.load(f['asset'] as String));
      }
      await loader.load();
    }
  }
}

/// Answers the sensor channels with silence. A phone that lies still.
void muteSensors() {
  for (final sensor in ['accelerometer', 'user_accel', 'gyroscope', 'magnetometer', 'barometer']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      EventChannel('dev.fluttercommunity.plus/sensors/$sensor'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
  }
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
    (_) async => null,
  );
}

/// Writes what is on screen to build/shots/[name].png.
Future<void> shoot(WidgetTester tester, String name, {double scale = 2}) async {
  final view = tester.view;
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(
      Offset.zero & (view.physicalSize),
      pixelRatio: scale / view.devicePixelRatio,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/shots/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// A phone-sized window. 390 x 844 is the middle of the range we design for.
void usePhone(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double ratio = 2,
}) {
  tester.view
    ..physicalSize = size * ratio
    ..devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
}
