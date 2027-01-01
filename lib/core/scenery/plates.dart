import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show ChangeNotifier, kIsWeb;
import 'package:flutter/scheduler.dart' show SchedulerBinding;

/// A picture that is kept: [from] is all of it, in pixels, and [to] is the place
/// it shows.
typedef Plate = ({Image image, Rect from, Rect to});

/// Whatever stands still in a picture, drawn once and then kept.
///
/// A phone draws every shape anew for every frame, and a scene has hundreds of
/// them. A plate it only has to lay down. So a range of hills is drawn for the
/// light that falls on it, and after that it is just moved about.
///
/// Whoever paints with them listens to them. They speak up when they would like
/// to be painted once more.
class Plates extends ChangeNotifier {
  Plates();

  /// Nothing in a browser. That would have to fetch every plate back from its
  /// graphics card, and it remembers by itself what it has drawn.
  static Plates? onPhones() => kIsWeb ? null : Plates();

  final _made = <Object, Plate>{};
  Object? _subject;
  double _ratio = 1;
  int _calm = 0;

  /// A phone that is short of room may refuse one. Then it is left in peace.
  bool _refused = false;

  /// Finer than this nobody sees, and it would take a lot of room.
  static const _finest = 3.0;

  /// The longest picture, in pixels, that even an old phone takes.
  static const _longest = 4096.0;

  /// After this many looks at the same thing it has come to rest.
  static const _atRest = 6;

  static final _pen = Paint()..filterQuality = FilterQuality.low;

  /// How many there are, for a test to count.
  int get count => _made.length;

  /// Turns to [subject], which is the scene with its size and its light, on a
  /// screen with [ratio] pixels to the point. What was made for another one goes.
  ///
  /// Says whether plates are worth making. While the sun is rising the subject
  /// is a new one in every frame, and then it is better to paint it directly.
  bool turnTo(Object subject, double ratio) {
    if (_refused) return false;
    if (_subject != subject || _ratio != ratio) {
      _calm = _subject == null ? _atRest : 0;
      _clear();
      _subject = subject;
      _ratio = ratio;
    } else if (_calm < _atRest) {
      _calm++;
    }
    if (_calm == _atRest) return true;
    // Nothing else may call for another look.
    if (hasListeners) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (hasListeners) notifyListeners();
      });
    }
    return false;
  }

  /// The plate called [name], which shows [area]. The first time [paint] has to
  /// make it.
  Plate of(Object name, Rect area, void Function(Canvas canvas) paint) =>
      _made[name] ??= _make(area, paint);

  /// Lays that plate down where it belongs.
  void lay(Canvas canvas, Object name, Rect area, void Function(Canvas canvas) paint) {
    if (area.isEmpty) return;
    if (_refused) return paint(canvas);
    final plate = of(name, area, paint);
    try {
      canvas.drawImageRect(plate.image, plate.from, plate.to, _pen);
    } on PictureRasterizationException {
      _clear();
      _refused = true;
      paint(canvas);
    }
  }

  Plate _make(Rect area, void Function(Canvas canvas) paint) {
    final ratio = math.min(math.min(_ratio, _finest), _longest / (area.longestSide + 2));
    // On whole pixels, so that it lies there as sharp as if it were painted.
    final left = (area.left * ratio).floor(), top = (area.top * ratio).floor();
    final width = (area.right * ratio).ceil() - left, height = (area.bottom * ratio).ceil() - top;
    final recorder = PictureRecorder();
    paint(
      Canvas(recorder)
        ..translate(-left.toDouble(), -top.toDouble())
        ..scale(ratio),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return (
      image: image,
      from: Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      to: Rect.fromLTWH(left / ratio, top / ratio, width / ratio, height / ratio),
    );
  }

  void _clear() {
    for (final plate in _made.values) {
      plate.image.dispose();
    }
    _made.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }
}

extension Keeping on Plates? {
  /// Lays a plate down, or paints directly where nothing is kept.
  void keep(Canvas canvas, Object name, Rect area, void Function(Canvas canvas) paint) =>
      this == null ? paint(canvas) : this!.lay(canvas, name, area, paint);
}
