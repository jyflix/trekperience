/// Draws every icon and launch image from the one mark in
/// `lib/core/ui/trail_mark.dart`.
///
/// Run it after changing the mark: `flutter test tool/draw_icons.dart`
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/theme/palette.dart';
import 'package:trekperience/core/ui/milestone.dart';
import 'package:trekperience/core/ui/trail_mark.dart';

const _blue = Color(0xFF1C5B7D);

void main() {
  testWidgets('draw icons', (tester) async {
    await tester.runAsync(() async {
      await _ios();
      await _android();
      await _web();
    });
  });
}

Future<void> _ios() async {
  const icons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
  for (final f in Directory(icons).listSync().whereType<File>()) {
    if (f.path.endsWith('.png')) f.deleteSync();
  }
  await _png('$icons/AppIcon.png', 1024, ground: _blue, share: .70, opaque: true);
  // The system puts its own dark ground behind these two.
  await _png('$icons/AppIcon-dark.png', 1024, share: .70);
  await _png('$icons/AppIcon-tinted.png', 1024, share: .70, mono: true);
  _write('$icons/Contents.json', '''
{
  "images" : [
    { "filename" : "AppIcon.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    {
      "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
      "filename" : "AppIcon-dark.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024"
    },
    {
      "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ],
      "filename" : "AppIcon-tinted.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024"
    }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
''');

  const launch = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';
  for (final (scale, suffix) in [(1, ''), (2, '@2x'), (3, '@3x')]) {
    await _mark('$launch/LaunchImage$suffix.png', 100.0 * scale);
  }
  String channel(double v) => v.toStringAsFixed(3);
  String color(Color c) =>
      '"color" : { "color-space" : "srgb", "components" : '
      '{ "alpha" : "1.000", "blue" : "${channel(c.b)}", "green" : "${channel(c.g)}", "red" : "${channel(c.r)}" } }';
  _write('ios/Runner/Assets.xcassets/Ground.colorset/Contents.json', '''
{
  "colors" : [
    { ${color(Palette.day.ground)}, "idiom" : "universal" },
    {
      "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
      ${color(Palette.dark.ground)}, "idiom" : "universal"
    }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
''');
}

Future<void> _android() async {
  const res = 'android/app/src/main/res';
  for (final (density, size) in [
    ('mdpi', 48),
    ('hdpi', 72),
    ('xhdpi', 96),
    ('xxhdpi', 144),
    ('xxxhdpi', 192),
  ]) {
    await _png('$res/mipmap-$density/ic_launcher.png', size, ground: _blue, share: .68, round: .22);
  }
  const stone = 'M0,37A37,37 0 0,1 74,37L74,94Q74,100 68,100L6,100Q0,100 0,94Z';
  const sky = 'M0,72L0,37A37,37 0 0,1 74,37L74,72L51,46L47,49L36,31L17,62.5L12,60Z';
  final trail = _trailData();
  String path(String data, Color color, [double alpha = 1]) =>
      '<path android:pathData="$data" android:fillColor="${_hex(color)}"${alpha < 1 ? ' android:fillAlpha="$alpha"' : ''}/>';
  String vector(double view, double markHeight, List<String> paths, {double? dp}) {
    final s = markHeight / 100;
    final size = dp ?? view;
    return '''
<?xml version="1.0" encoding="utf-8"?>
<!-- Drawn by tool/draw_icons.dart. Change the mark there. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="${_n(size)}dp" android:height="${_n(size)}dp"
    android:viewportWidth="${_n(view)}" android:viewportHeight="${_n(view)}">
    <group android:translateX="${_n((view - 74 * s) / 2)}" android:translateY="${_n((view - 100 * s) / 2)}"
        android:scaleX="${_n(s)}" android:scaleY="${_n(s)}">
        ${paths.join('\n        ')}
    </group>
</vector>
''';
  }

  final full = [
    path(stone, StonePaint.white),
    path(sky, TrailMark.capYellow),
    path(trail, StonePaint.ink),
  ];
  // Themed icons and the status bar keep only the shape, so the snow is either
  // thinner than the rest or left out.
  const white = Color(0xFFFFFFFF);
  _write('$res/drawable/ic_launcher_foreground.xml', vector(108, 58, full));
  _write(
    '$res/drawable/ic_launcher_monochrome.xml',
    vector(108, 58, [path(stone, white, .4), path(sky, white), path(trail, white)]),
  );
  _write(
    '$res/drawable/ic_notification.xml',
    vector(24, 22, [path(sky, white), path(trail, white)]),
  );
  // Android 12 and later show the middle two thirds of this.
  _write('$res/drawable/launch_mark.xml', vector(288, 100, full));
  _write('$res/mipmap-anydpi-v26/ic_launcher.xml', '''
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/icon_ground"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>
</adaptive-icon>
''');
  String colors(Palette p) =>
      '''
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ground">${_hex(p.ground)}</color>
    <color name="icon_ground">${_hex(_blue)}</color>
</resources>
''';
  _write('$res/values/colors.xml', colors(Palette.day));
  _write('$res/values-night/colors.xml', colors(Palette.dark));
}

Future<void> _web() async {
  if (!Directory('web').existsSync()) return;
  await _png('web/favicon.png', 64, ground: _blue, share: .74, round: .22);
  for (final size in [192, 512]) {
    await _png('web/icons/Icon-$size.png', size, ground: _blue, share: .68, round: .22);
    await _png('web/icons/Icon-maskable-$size.png', size, ground: _blue, share: .58, opaque: true);
  }
}

/// A square icon with the mark [share] of its height.
Future<void> _png(
  String file,
  int size, {
  required double share,
  Color? ground,
  double round = 0,
  bool opaque = false,
  bool mono = false,
}) => _save(file, size, size, opaque: opaque, (canvas) {
  final s = size.toDouble();
  if (ground != null) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s, s), Radius.circular(s * round)),
      Paint()..color = ground,
    );
  }
  final h = s * share, w = h * TrailMark.aspect;
  canvas.translate((s - w) / 2, (s - h) / 2);
  TrailMarkPainter(
    sky: mono ? const Color(0xFFB0B0B0) : TrailMark.capYellow,
    trail: mono ? const Color(0xFF1A1A1A) : StonePaint.ink,
    snow: mono ? const Color(0xFFFFFFFF) : StonePaint.white,
  ).paint(canvas, Size(w, h));
});

/// The bare mark, [height] pixels tall.
Future<void> _mark(String file, double height) => _save(
  file,
  (height * TrailMark.aspect).round(),
  height.round(),
  (canvas) => const TrailMarkPainter().paint(canvas, Size(height * TrailMark.aspect, height)),
);

Future<void> _save(
  String file,
  int w,
  int h,
  void Function(Canvas) draw, {
  bool opaque = false,
}) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(w, h);
  final bytes = opaque
      ? _solidPng((await image.toByteData())!.buffer.asUint8List(), w, h)
      : (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  image.dispose();
  File(file)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes);
}

/// A PNG with no alpha channel at all. The App Store refuses icons that have
/// one, and the engine's own encoder always adds it.
Uint8List _solidPng(Uint8List rgba, int w, int h) {
  final rows = BytesBuilder();
  for (var y = 0; y < h; y++) {
    rows.addByte(0);
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      rows.add([rgba[i], rgba[i + 1], rgba[i + 2]]);
    }
  }
  final out = BytesBuilder()..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc(body)));
  }

  chunk('IHDR', [..._u32(w), ..._u32(h), 8, 2, 0, 0, 0]);
  chunk('IDAT', ZLibEncoder(level: 9).convert(rows.takeBytes()));
  chunk('IEND', const []);
  return out.takeBytes();
}

List<int> _u32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];

int _crc(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

void _write(String file, String text) => File(file)
  ..parent.createSync(recursive: true)
  ..writeAsStringSync(text);

String _trailData() {
  const steps = 22;
  final left = <Offset>[], right = <Offset>[];
  for (var i = 0; i <= steps; i++) {
    final (at, half) = TrailMarkPainter.trailAt(i / steps);
    left.add(at.translate(-half, 0));
    right.add(at.translate(half, 0));
  }
  final all = [...left, ...right.reversed];
  return '${[for (final (i, p) in all.indexed) '${i == 0 ? 'M' : 'L'}${_n(p.dx)},${_n(p.dy)}'].join()}Z';
}

String _n(double v) {
  final s = v.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
