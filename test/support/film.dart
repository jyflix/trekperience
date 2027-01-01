import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show Element;
import 'package:flutter_test/flutter_test.dart';

/// Films the app frame by frame and hands the frames to ffmpeg, which has to be
/// installed. Time in a test stands still between frames, so the film is
/// smooth however long each one takes to draw.
///
/// ```dart
/// final film = await Film.start(tester, 'boarding_pass');
/// await film.roll(1200);
/// await film.tap(find.text('Turn it over'));
/// await film.roll(1500);
/// await film.end(); // build/film/boarding_pass.mp4
/// ```
class Film {
  Film._(this._tester, this._ffmpeg, this._scale, this.fps);

  final WidgetTester _tester;
  final Process _ffmpeg;
  final double _scale;
  final int fps;

  /// Leftover time shorter than a frame, in microseconds.
  int _owed = 0;

  /// Where a finger is on the glass, so that one can see who moves what.
  ui.Offset? _finger;

  static Future<Film> start(
    WidgetTester tester,
    String name, {
    int fps = 30,
    double scale = 2,
  }) async {
    final view = tester.view;
    final size = (view.physicalSize * (scale / view.devicePixelRatio));
    final out = File('build/film/$name.mp4')..parent.createSync(recursive: true);
    final ffmpeg = await tester.runAsync(
      () => Process.start('ffmpeg', [
        ...['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba'],
        ...['-s', '${size.width.round()}x${size.height.round()}', '-r', '$fps', '-i', '-'],
        ...['-c:v', 'libx264', '-crf', '12', '-preset', 'veryfast', '-pix_fmt', 'yuv420p'],
        out.path,
      ]),
    );
    ffmpeg!.stderr.listen(stderr.add);
    return Film._(tester, ffmpeg, scale, fps);
  }

  /// Lets [milliseconds] of the app's time pass in front of the camera.
  Future<void> roll(int milliseconds) async {
    _owed += milliseconds * 1000;
    final frame = Duration(microseconds: Duration.microsecondsPerSecond ~/ fps);
    while (_owed >= frame.inMicroseconds) {
      _owed -= frame.inMicroseconds;
      await _tester.pump(frame);
      await _tester.runAsync(_capture);
    }
  }

  /// Puts a finger on [what] and lifts it again.
  Future<void> tap(FinderBase<Element> what) async {
    _finger = _tester.getCenter(what);
    await roll(100);
    await _tester.tapAt(_finger!);
    await roll(100);
    _finger = null;
  }

  /// Moves a finger by [by] within [milliseconds], slowing down towards the end.
  Future<void> drag(ui.Offset from, ui.Offset by, {int milliseconds = 600}) async {
    _finger = from;
    final hand = await _tester.startGesture(from);
    final steps = (milliseconds * fps / 1000).round();
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      _finger = from + by * (1 - (1 - t) * (1 - t));
      await hand.moveTo(_finger!);
      await roll(1000 ~/ fps);
    }
    await hand.up();
    _finger = null;
  }

  /// Finishes the film.
  Future<void> end() async {
    await _tester.runAsync(() async {
      await _ffmpeg.stdin.close();
      final code = await _ffmpeg.exitCode;
      if (code != 0) throw StateError('ffmpeg stopped with $code');
    });
  }

  Future<void> _capture() async {
    final view = _tester.view;
    final layer = _tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    var image = await layer.toImage(
      Offset.zero & view.physicalSize,
      pixelRatio: _scale / view.devicePixelRatio,
    );
    if (_finger case final at?) image = await _withFinger(image, at * _scale);
    final bytes = await image.toByteData();
    image.dispose();
    _ffmpeg.stdin.add(bytes!.buffer.asUint8List());
    await _ffmpeg.stdin.flush();
  }

  Future<ui.Image> _withFinger(ui.Image picture, ui.Offset at) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawImage(picture, Offset.zero, ui.Paint())
      ..drawCircle(at, 21 * _scale, ui.Paint()..color = const ui.Color(0x38000000))
      ..drawCircle(at, 19 * _scale, ui.Paint()..color = const ui.Color(0x8CFFFFFF));
    final drawn = recorder.endRecording();
    final image = await drawn.toImage(picture.width, picture.height);
    drawn.dispose();
    picture.dispose();
    return image;
  }
}
