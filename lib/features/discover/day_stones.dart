import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart' show StonePaint;
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The paint on the cap of a day.
abstract final class DayPaint {
  static const weekend = Color(0xFF9FB0BA);
  static const holiday = Color(0xFF2E9160);
  static const leave = Color(0xFFFFC426);

  static Color of(FreeBy why) => switch (why) {
    FreeBy.weekend => weekend,
    FreeBy.holiday => holiday,
    FreeBy.leave => leave,
  };

  /// Said without colour as well.
  static IconData? iconOf(FreeBy why) => switch (why) {
    FreeBy.weekend => null,
    FreeBy.holiday => Icons.star_rounded,
    FreeBy.leave => Icons.add_rounded,
  };
}

/// How a day stands: the room it takes along the road, and how far it has
/// risen from a kerbstone to a milestone.
typedef _Stand = ({double room, double rise, FreeBy why});

/// The days of a break along a road, with the working day on either side.
///
/// Working days lie flat, as kerbstones. Days off stand, as milestones. When
/// [free] grows by a day of leave, its kerbstone rises and closes the gap.
class DayStones extends StatefulWidget {
  const DayStones({required this.free, this.fromGround = true, super.key});

  final Break free;

  /// Whether the stones rise the first time they are seen.
  final bool fromGround;

  static const double stone = 74;

  /// What the words under the road need.
  static double wordsHeight(BuildContext context) => 12 * _scaleOf(context) * 1.3 + 8;

  static double _scaleOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(12) / 12;

  @override
  State<DayStones> createState() => _DayStonesState();
}

class _DayStonesState extends State<DayStones> with SingleTickerProviderStateMixin {
  late final _play = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  final _words = <(String, Color, double), TextPainter>{};
  late Map<DateTime, _Stand> _from, _to;
  bool _begun = false;

  Map<DateTime, _Stand> _standing(Break free) => {
    free.from.plusDays(-1): (room: 1, rise: 0, why: FreeBy.weekend),
    for (final day in free.days) day: (room: 1, rise: 1, why: free.why(day)),
    free.to.plusDays(1): (room: 1, rise: 0, why: FreeBy.weekend),
  };

  @override
  void initState() {
    super.initState();
    _to = _standing(widget.free);
    _from = widget.fromGround
        ? {
            for (final MapEntry(:key, :value) in _to.entries)
              key: (room: 1, rise: 0, why: value.why),
          }
        : _to;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    widget.fromGround && !Motion.reduced(context) ? _play.forward() : _play.value = 1;
  }

  @override
  void didUpdateWidget(DayStones old) {
    super.didUpdateWidget(old);
    final next = _standing(widget.free);
    if (next.length == _to.length && next.entries.every((e) => _to[e.key] == e.value)) return;
    final now = _looks(_from, _to, _play.value);
    _from = {for (final (:day, :stand) in now) day: stand};
    _to = next;
    Motion.reduced(context) ? _play.value = 1 : _play.forward(from: 0);
  }

  @override
  void dispose() {
    _play.dispose();
    for (final word in _words.values) {
      word.dispose();
    }
    super.dispose();
  }

  TextPainter _word(String text, TextStyle style) => _words.putIfAbsent(
    (text, style.color!, style.fontSize!),
    () => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  String get _said => [
    for (final day in widget.free.days)
      '${Format.day(day)}, ${switch (widget.free.why(day)) {
        FreeBy.weekend => 'weekend',
        FreeBy.leave => 'leave',
        FreeBy.holiday => [for (final off in widget.free.holidays)
          if (off.date.isSameDay(day)) off.holiday.name].join(' and '),
      }}',
  ].join('. ');

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: _said,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _StonesPainter(
          play: _play,
          from: _from,
          to: _to,
          c: context.palette,
          word: _word,
          scale: DayStones._scaleOf(context),
          words: DayStones.wordsHeight(context),
          side: Space.sideOf(context),
        ),
      ),
    ),
  );
}

/// Where everything is at [t] on the way from one row of days to the next.
List<({DateTime day, _Stand stand})> _looks(
  Map<DateTime, _Stand> from,
  Map<DateTime, _Stand> to,
  double t,
) {
  final days = {...from.keys, ...to.keys}.toList()..sort();
  // One after the other, like a hand going along them.
  const lag = .07;
  final whole = 1 + lag * (days.length - 1);
  return [
    for (final (i, day) in days.indexed)
      if ((from[day] ?? _gone(to[day]!), to[day] ?? _gone(from[day]!)) case (final a, final b))
        if (clamp01(t * whole - i * lag) case final way)
          (
            day: day,
            stand: (
              room: lerp(a.room, b.room, Motion.cross.transform(t)),
              rise: lerp(
                a.rise,
                b.rise,
                (b.rise > a.rise ? Curves.easeOutBack : Motion.cross).transform(way),
              ),
              why: way < .2 && a.rise > 0 ? a.why : b.why,
            ),
          ),
  ];
}

_Stand _gone(_Stand there) => (room: 0, rise: 0, why: there.why);

class _StonesPainter extends CustomPainter {
  _StonesPainter({
    required this.play,
    required this.from,
    required this.to,
    required this.c,
    required this.word,
    required this.scale,
    required this.words,
    required this.side,
  }) : super(repaint: play);

  final Animation<double> play;
  final Map<DateTime, _Stand> from, to;
  final Palette c;
  final TextPainter Function(String text, TextStyle style) word;
  final double scale, words, side;

  static const _kerb = 13.0, _widest = 50.0, _between = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final looks = _looks(from, to, play.value);
    final road = size.height - words;
    _paintGround(canvas, size, road);

    final rooms = looks.fold(0.0, (sum, look) => sum + look.stand.room);
    final unit = math.min(_widest, (size.width - 2 * side + _between) / rooms);
    var x = side;
    for (final (:day, :stand) in looks) {
      final wide = unit * stand.room;
      if (wide > 6) _paintDay(canvas, day, stand, Rect.fromLTWH(x, 0, wide - _between, road + 4));
      x += wide;
    }
  }

  /// The land ends in a soft edge that the stones stand on.
  void _paintGround(Canvas canvas, Size size, double road) {
    final edge = Path()..moveTo(0, road);
    for (var x = 0.0; x < size.width + 12; x += 12) {
      edge.lineTo(x, road - 9 + math.sin(x * .013 + 1) * 3.5 + math.sin(x * .041) * 1.2);
    }
    edge
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(edge, Paint()..color = c.ground);
  }

  void _paintDay(Canvas canvas, DateTime day, _Stand stand, Rect place) {
    final up = clamp01(stand.rise);
    final full = math.min(DayStones.stone, place.width * 1.85);
    final height = lerp(_kerb, full, stand.rise);
    final box = Rect.fromLTWH(place.left, place.bottom - height, place.width, height);
    final shape = StoneBorder(foot: 3, rise: lerp(3, place.width / 2, up)).getOuterPath(box);

    canvas.drawOval(
      Rect.fromLTWH(box.left - 2, box.bottom - 4, box.width + 7, 8),
      Paint()..color = const Color(0xFF071219).withValues(alpha: c.night ? .4 : .14),
    );
    // Kerbs are painted black and white in turn.
    final dark = DateTime(2024).daysUntil(day).isOdd;
    final kerb = dark ? const Color(0xFF3A4953) : const Color(0xFFDDE2E1);
    final body = Color.lerp(kerb, StonePaint.white, clamp01(up * 2.2))!;
    canvas
      ..drawPath(
        shape.shift(const Offset(1.6, 0)),
        Paint()..color = Color.lerp(body, const Color(0xFF1E2C36), .46)!,
      )
      ..save()
      ..clipPath(shape)
      ..drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-.9, -1),
            end: const Alignment(.8, 1),
            colors: [body, Color.lerp(body, const Color(0xFF8A8F86), .2)!],
          ).createShader(box),
      );
    if (up > 0) {
      final cap = Rect.fromLTRB(box.left, box.top, box.right, box.top + box.height * .37 * up);
      canvas.drawRect(cap, Paint()..color = DayPaint.of(stand.why));
      if (DayPaint.iconOf(stand.why) case final icon? when up > .5) {
        final size = math.min(15.0, place.width * .42);
        final glyph = word(
          String.fromCharCode(icon.codePoint),
          TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size,
            height: 1,
            color: stand.why == FreeBy.leave ? StonePaint.ink : StonePaint.white,
          ),
        );
        glyph.paint(
          canvas,
          Offset(cap.center.dx - glyph.width / 2, cap.bottom - glyph.height - cap.height * .1),
        );
      }
      final number = word('${day.day}', Type.figure(22).copyWith(color: StonePaint.ink));
      final face = Rect.fromLTRB(box.left, cap.bottom, box.right, box.bottom);
      _paintWord(canvas, number, face.center, math.min(1, place.width * .74 / number.width) * up);
    }
    canvas.restore();

    final free = stand.rise > .5;
    final name = word(
      _names[day.weekday - 1],
      Type.caption
          .vary(width: 86, weight: free ? 640 : 520)
          .copyWith(color: free ? c.ink : c.inkSoft),
    );
    _paintWord(
      canvas,
      name,
      Offset(box.center.dx, place.bottom + 4 + (words - 4) / 2),
      math.min(scale, place.width / name.width) * clamp01(stand.room * 1.4),
    );
  }

  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  void _paintWord(Canvas canvas, TextPainter word, Offset centre, double scale) {
    if (scale <= .05) return;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(scale);
    word.paint(canvas, Offset(-word.width / 2, -word.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StonesPainter old) =>
      old.from != from || old.to != to || old.c != c || old.scale != scale || old.words != words;
}
