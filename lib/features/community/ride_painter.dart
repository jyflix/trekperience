import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../domain/role.dart';
import 'sitter.dart';

/// A window of the ride, with or without someone in it.
class RideSeat {
  const RideSeat({
    this.cap,
    this.coat = const Color(0xFF2E8C96),
    this.me = false,
    this.there = 1,
    this.lift = 0,
  });

  /// The role of whoever sits here. Null for a free seat.
  final Role? cap;
  final Color coat;

  /// The person holding the phone puts a hand up.
  final bool me;

  /// 0 still climbing in, 1 seated.
  final double there;

  /// How far their rucksack is above the roof: 0 lying on it, 1 not in sight.
  final double lift;
}

/// Draws a shared cab, a bus or a railway coach with one window per seat, and a
/// rucksack for everyone who is in.
///
/// Distances are in vehicle heights. The origin is on the road, at the back of
/// the vehicle, which faces right.
class RidePainter extends CustomPainter {
  RidePainter({
    required this.mode,
    required this.seats,
    required this.light,
    required this.unit,
    this.dip = 0,
    this.wave = 0,
  });

  /// One of `BuddyPlan.modes`.
  final String mode;

  /// From the front of the vehicle to the back.
  final List<RideSeat> seats;
  final Light light;

  /// Pixels for one vehicle height.
  final double unit;

  /// How far the springs are pressed down, in vehicle heights.
  final double dip;

  /// The turn of a waving hand.
  final double wave;

  static const _step = .40;

  /// The road under the wheels, from the bottom of the picture.
  static const ground = 10.0;

  /// How long a vehicle for [seats] people is.
  static double lengthFor(String mode, int seats) => switch (mode) {
    'Train' => seats * _coach + .3,
    'Bus' => .16 + seats * _step + .62,
    _ => .14 + seats * _step + .72,
  };

  static const _coach = .47;

  @override
  void paint(Canvas canvas, Size size) {
    final length = lengthFor(mode, seats.length);
    canvas.save();
    switch (mode) {
      case 'Train':
        // A train is longer than any picture of it.
        canvas
          ..translate(size.width / 2, size.height - ground)
          ..scale(unit);
        _train(canvas, size.width / unit);
      case 'Bus':
        canvas
          ..translate((size.width - length * unit) / 2, size.height - ground)
          ..scale(unit);
        _bus(canvas, length);
      default:
        canvas
          ..translate((size.width - length * unit) / 2, size.height - ground)
          ..scale(unit);
        _cab(canvas, length);
    }
    canvas.restore();
  }

  Paint _flat(Color c) => Paint()..color = light.flat(c);
  Paint _lit(Color c) => Paint()..color = light.lit(c);
  Paint _dark(Color c) => Paint()..color = light.shaded(c);

  // Shared cab

  void _cab(Canvas canvas, double length) {
    const body = Color(0xFF2B3B47), yellow = Color(0xFFFFC426);
    final front = .14 + seats.length * _step;
    _shadow(canvas, 0, length);
    canvas
      ..save()
      ..translate(0, dip);
    _rack(canvas, .10, front - .04, -1.0);
    final shape = Path()
      ..moveTo(.02, -.19)
      ..lineTo(0, -.54)
      ..lineTo(.05, -.93)
      ..quadraticBezierTo(.06, -.99, .13, -.99)
      ..lineTo(front - .04, -.99)
      ..quadraticBezierTo(front + .02, -.99, front + .05, -.95)
      ..lineTo(front + .22, -.60)
      ..lineTo(length - .10, -.54)
      ..quadraticBezierTo(length, -.52, length, -.43)
      ..lineTo(length - .01, -.19)
      ..close();
    canvas
      ..drawPath(shape, _flat(yellow))
      ..save()
      ..clipPath(shape)
      ..drawRect(Rect.fromLTRB(-1, -.57, length + 1, 0), _flat(body))
      ..drawRect(Rect.fromLTRB(-1, -.57, length + 1, -.49), _lit(const Color(0xFF465B69)))
      ..drawRect(Rect.fromLTRB(-1, -.28, length + 1, 0), _dark(body))
      ..drawRect(Rect.fromLTRB(-1, -1, length + 1, -.955), _lit(const Color(0xFFFFDB6E)))
      ..restore();
    // The windscreen, seen from the side.
    canvas.drawPath(
      Path()
        ..moveTo(front + .005, -.92)
        ..lineTo(front + .045, -.92)
        ..lineTo(front + .18, -.61)
        ..lineTo(front + .005, -.61)
        ..close(),
      Paint()..color = _glass,
    );
    for (final (i, seat) in seats.indexed) {
      final right = front - i * _step - .03;
      _window(canvas, Rect.fromLTRB(right - .33, -.92, right, -.60), seat);
      // A door for every second window.
      if (i.isEven) {
        canvas
          ..drawLine(
            Offset(right - .365, -.57),
            Offset(right - .365, -.22),
            Paint()
              ..color = light.shaded(const Color(0xFF16222B))
              ..strokeWidth = .014,
          )
          ..drawRRect(
            RRect.fromLTRBR(right - .33, -.47, right - .25, -.445, const Radius.circular(.01)),
            _lit(const Color(0xFFB9C4CB)),
          );
      }
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(length - .07, -.28, length + .03, -.19, const Radius.circular(.03)),
        _dark(const Color(0xFF8A98A2)),
      )
      ..drawRRect(
        RRect.fromLTRBR(-.03, -.28, .07, -.19, const Radius.circular(.03)),
        _dark(const Color(0xFF8A98A2)),
      )
      ..drawRect(const Rect.fromLTRB(.005, -.50, .03, -.40), _lit(const Color(0xFFD93A2C)));
    _headlight(canvas, Offset(length - .035, -.42));
    canvas.restore();
    _wheel(canvas, .30);
    _wheel(canvas, length - .32);
  }

  // State transport bus

  void _bus(Canvas canvas, double length) {
    const red = Color(0xFFCB3B2E), cream = Color(0xFFF6E7C4);
    final front = .16 + seats.length * _step;
    _shadow(canvas, 0, length);
    canvas
      ..save()
      ..translate(0, dip);
    _rack(canvas, .12, front - .06, -1.10);
    final shape = Path()
      ..moveTo(.02, -.19)
      ..lineTo(0, -1.0)
      ..quadraticBezierTo(0, -1.09, .09, -1.09)
      ..lineTo(length - .16, -1.09)
      ..quadraticBezierTo(length - .07, -1.09, length - .05, -1.0)
      ..lineTo(length, -.56)
      ..lineTo(length, -.19)
      ..close();
    canvas
      ..drawPath(shape, _flat(red))
      ..save()
      ..clipPath(shape)
      ..drawRect(Rect.fromLTRB(-1, -1.0, length + 1, -.56), _flat(cream))
      ..drawRect(Rect.fromLTRB(-1, -1.2, length + 1, -1.045), _lit(const Color(0xFFE25A48)))
      ..drawRect(Rect.fromLTRB(-1, -.44, length + 1, -.40), _flat(cream))
      ..drawRect(Rect.fromLTRB(-1, -.28, length + 1, 0), _dark(red))
      ..drawPath(
        Path()
          ..moveTo(length - .20, -.97)
          ..lineTo(length - .05, -.97)
          ..lineTo(length + .01, -.58)
          ..lineTo(length - .20, -.58)
          ..close(),
        Paint()..color = _glass,
      )
      ..restore();
    for (final (i, seat) in seats.indexed) {
      final right = front - i * _step - .03;
      _window(canvas, Rect.fromLTRB(right - .33, -.95, right, -.61), seat);
    }
    // The folding door.
    final door = Rect.fromLTRB(front + .05, -.95, front + .28, -.23);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(door, const Radius.circular(.02)),
        _dark(const Color(0xFF8E2A22)),
      )
      ..drawRect(
        Rect.fromLTRB(door.left + .02, door.top + .03, door.center.dx - .008, -.50),
        Paint()..color = _glass,
      )
      ..drawRect(
        Rect.fromLTRB(door.center.dx + .008, door.top + .03, door.right - .02, -.50),
        Paint()..color = _glass,
      )
      ..drawRRect(
        RRect.fromLTRBR(length - .05, -.29, length + .03, -.19, const Radius.circular(.03)),
        _dark(const Color(0xFF8A98A2)),
      );
    _headlight(canvas, Offset(length - .03, -.36));
    canvas.restore();
    _wheel(canvas, .34);
    _wheel(canvas, front + .16);
  }

  // Railway coach

  void _train(Canvas canvas, double width) {
    const blue = Color(0xFF2E62A6), cream = Color(0xFFF1E3BE);
    final half = width / 2 + .4;
    // Rails on their sleepers.
    for (var x = -half; x < half; x += .26) {
      canvas.drawRect(Rect.fromLTWH(x, -.035, .15, .04), _dark(const Color(0xFF8C7B68)));
    }
    canvas
      ..drawRect(Rect.fromLTRB(-half, -.065, half, -.035), _lit(const Color(0xFF9DA9B2)))
      ..save()
      ..translate(0, dip * .4)
      ..drawRect(Rect.fromLTRB(-half, -.30, half, -.18), _dark(const Color(0xFF39434C)));
    for (final x in [-half * .78, -half * .78 + .34, half * .78 - .34, half * .78]) {
      canvas
        ..drawCircle(Offset(x, -.17), .115, _dark(const Color(0xFF39434C)))
        ..drawCircle(Offset(x, -.17), .05, _flat(const Color(0xFF9DA9B2)));
    }
    canvas
      ..drawRect(Rect.fromLTRB(-half, -1.05, half, -.26), _flat(blue))
      ..drawRect(Rect.fromLTRB(-half, -1.05, half, -1.0), _lit(const Color(0xFF5A8CCB)))
      ..drawRect(Rect.fromLTRB(-half, -.47, half, -.42), _flat(cream))
      ..drawRect(Rect.fromLTRB(-half, -.33, half, -.26), _dark(blue))
      ..drawRect(Rect.fromLTRB(-half, -1.13, half, -1.05), _lit(const Color(0xFFB9C4CB)))
      ..drawRect(Rect.fromLTRB(-half, -1.07, half, -1.05), _dark(const Color(0xFF8A98A2)));
    final first = (seats.length - 1) / 2;
    final beyond = (half / _coach).ceil() + 1;
    for (var i = -beyond; i < seats.length + beyond; i++) {
      final x = (first - i) * _coach;
      final pane = Rect.fromCenter(center: Offset(x, -.755), width: .34, height: .36);
      if (i >= 0 && i < seats.length) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(pane.inflate(.03), const Radius.circular(.04)),
          _lit(cream),
        );
        _window(canvas, pane, seats[i], bars: true);
      } else {
        // Other people's compartments.
        canvas.drawRRect(
          RRect.fromRectAndRadius(pane, const Radius.circular(.03)),
          _dark(const Color(0xFF22405F)),
        );
      }
    }
    canvas.restore();
  }

  // Parts

  Color get _glass =>
      Color.lerp(light.flat(const Color(0xFFBFDDE8)), const Color(0xFFFFD98E), light.night * .85)!;

  void _window(Canvas canvas, Rect pane, RideSeat seat, {bool bars = false}) {
    final frame = RRect.fromRectAndRadius(pane, const Radius.circular(.035));
    final sill = pane.bottom;
    final mid = pane.center.dx;
    canvas
      ..drawRRect(frame, Paint()..color = _glass)
      ..save()
      ..clipRRect(frame)
      // The back of the seat.
      ..drawRRect(
        RRect.fromLTRBR(mid - .15, sill - .20, mid - .02, sill + .1, const Radius.circular(.05)),
        Paint()..color = Color.lerp(_glass, const Color(0xFF42566B), .55)!,
      );
    if (seat.cap case final cap?) {
      final rise = Curves.easeOutBack.transform(clamp01(seat.there));
      canvas
        ..save()
        ..translate(mid + .01, sill + .34 * (1 - rise));
      _bust(canvas, cap.cap, seat);
      canvas.restore();
    }
    if (bars) {
      final bar = Paint()
        ..color = light.flat(const Color(0xFF5E7184)).withValues(alpha: .85)
        ..strokeWidth = .012;
      for (var i = 1; i < 4; i++) {
        final y = lerp(pane.top, pane.bottom, i / 4);
        canvas.drawLine(Offset(pane.left, y), Offset(pane.right, y), bar);
      }
    }
    canvas.restore();
  }

  /// Colours inside: daylight by day, the cabin lamp after dark.
  Color _indoors(Color c) => Color.lerp(
    light.lit(c),
    Color.lerp(c, const Color(0xFF8A4A12), .22),
    clamp01(light.night * 1.3),
  )!;

  void _bust(Canvas canvas, Color cap, RideSeat seat) {
    final skin = Paint()..color = _indoors(const Color(0xFFA9714D));
    canvas
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, .015), width: .25, height: .20),
        Paint()..color = _indoors(seat.coat),
      )
      ..drawCircle(const Offset(.012, -.145), .074, skin)
      ..drawPath(
        Path()
          ..moveTo(-.075, -.135)
          ..cubicTo(-.085, -.25, .045, -.27, .084, -.17)
          ..close(),
        Paint()..color = _indoors(cap),
      )
      ..drawLine(
        const Offset(-.066, -.140),
        const Offset(.082, -.168),
        Paint()
          ..color = _indoors(Color.lerp(cap, Colors.white, .35)!)
          ..strokeWidth = .028
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(const Offset(-.018, -.240), .024, Paint()..color = _indoors(cap));
    if (!seat.me) return;
    canvas
      ..save()
      ..translate(.095, -.02)
      ..rotate(.28 + wave * .45)
      ..drawLine(
        Offset.zero,
        const Offset(0, -.15),
        Paint()
          ..color = Color.lerp(_indoors(seat.coat), Colors.white, .14)!
          ..strokeWidth = .052
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(const Offset(0, -.185), .034, skin)
      ..restore();
  }

  /// A rail on the roof, with a rucksack for everyone who is in.
  void _rack(Canvas canvas, double from, double to, double y) {
    for (final (i, seat) in seats.indexed) {
      if (seat.cap == null || seat.lift >= 1) continue;
      final h = .19 + (i % 2) * .03;
      Paint cloth(Color c) => Paint()..color = c.withValues(alpha: clamp01((1 - seat.lift) * 4));
      canvas
        ..save()
        ..translate(to - .17 - i * _step, y - .015 - .62 * seat.lift)
        ..rotate((i.isEven ? .05 : -.07) + seat.lift * .5)
        ..drawRRect(
          RRect.fromLTRBR(-.12, -h, .12, .01, const Radius.circular(.055)),
          cloth(light.flat(seat.coat)),
        )
        ..drawRRect(
          RRect.fromLTRBR(-.12, -h, .12, -h * .62, const Radius.circular(.05)),
          cloth(light.lit(Color.lerp(seat.coat, Colors.white, .22)!)),
        )
        ..drawRRect(
          RRect.fromLTRBR(-.06, -h * .46, .06, -.025, const Radius.circular(.02)),
          cloth(light.shaded(seat.coat)),
        )
        ..restore();
    }
    final rail = Paint()
      ..color = light.flat(const Color(0xFF9DA9B2))
      ..strokeWidth = .022
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(from, y - .055), Offset(to, y - .055), rail);
    for (var x = from; x <= to + .001; x += (to - from) / 3) {
      canvas.drawLine(Offset(x, y - .055), Offset(x, y + .01), rail);
    }
  }

  void _wheel(Canvas canvas, double x) {
    final at = Offset(x, -.155);
    canvas
      ..drawCircle(at, .185, _dark(const Color(0xFF1B252D)))
      ..drawCircle(at, .155, _dark(const Color(0xFF2A363F)))
      ..drawCircle(at, .08, _flat(const Color(0xFFC4CED5)))
      ..drawCircle(at, .03, _dark(const Color(0xFF6B7881)));
  }

  void _headlight(Canvas canvas, Offset at) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: .05, height: .11),
        const Radius.circular(.02),
      ),
      Paint()..color = const Color(0xFFFFEDB5),
    );
    if (light.night < .3) return;
    canvas.drawPath(
      Path()
        ..moveTo(at.dx, at.dy - .03)
        ..lineTo(at.dx + 1.6, at.dy - .12)
        ..lineTo(at.dx + 1.6, 0)
        ..lineTo(at.dx, at.dy + .04)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFFFEDB5).withValues(alpha: .5 * light.night),
            const Color(0x00FFEDB5),
          ],
        ).createShader(Rect.fromLTWH(at.dx, -.6, 1.6, .6)),
    );
  }

  void _shadow(Canvas canvas, double from, double to) => canvas.drawOval(
    Rect.fromLTRB(from - .08, -.05, to + .10, .05),
    Paint()..color = const Color(0xFF0B1822).withValues(alpha: .28),
  );

  @override
  bool shouldRepaint(RidePainter old) =>
      old.mode != mode ||
      old.seats != seats ||
      old.light != light ||
      old.unit != unit ||
      old.dip != dip ||
      old.wave != wave;
}

/// A coat for [id], always the same one.
Color coatOf(String id) =>
    Sitter.coats[id.codeUnits.fold(0, (a, b) => a * 31 + b) % Sitter.coats.length];

/// The road or the railway bed the ride stands on.
class RoadPainter extends CustomPainter {
  const RoadPainter(this.light, {required this.rails});

  final Light light;
  final bool rails;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bed = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w + 6; x += 6) {
      bed.lineTo(x, 3 + math.sin(x * .05) * 1.2 + math.sin(x * .13) * .8);
    }
    bed
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(bed, Paint()..color = light.flat(rails ? _ballast : _verge));
    if (rails) return;
    canvas.drawRect(
      Rect.fromLTRB(0, 7, w, h),
      Paint()..color = light.flat(const Color(0xFF59656F)),
    );
    final paint = Paint()..color = light.lit(Matter.lime);
    for (var x = -6.0; x < w; x += 34) {
      canvas.drawRect(Rect.fromLTWH(x, 7 + (h - 7) * .36, 18, 2.2), paint);
    }
  }

  static const _ballast = Color(0xFF8D8579);
  static const _verge = Color(0xFF9B8B6C);

  @override
  bool shouldRepaint(RoadPainter old) => old.light != light || old.rails != rails;
}
