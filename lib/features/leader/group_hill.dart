import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart' show Air;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'day_ridge.dart';
import 'trail_day.dart';

/// Somebody in the group, as a stone on the hill.
typedef Walker = ({String name, bool flagged});

/// The day's walk as the near ridge of the page, with the group on it in single
/// file where it should be by now. Whoever is flagged carries a pennant.
///
/// Made to stand at the foot of a scene: it is see-through above the line and
/// page-coloured below it. On opening, the group walks in from this morning's
/// camp.
class GroupHill extends ConsumerStatefulWidget {
  const GroupHill({
    required this.day,
    required this.km,
    required this.walkers,
    required this.hour,
    required this.label,
    this.bare = 0,
    this.mark,
    this.times,
    this.onTap,
    super.key,
  });

  final TrailDay day;

  /// From this morning's camp.
  final double km;
  final List<Walker> walkers;

  /// Seats without a person: somebody who never came, or a name the app does
  /// not know. They stand at the start, unpainted.
  final int bare;

  /// The place to name between the two ends. Null shows the next one.
  final DayPoint? mark;
  final DayTimes? times;

  /// For the light on tonight's tents.
  final double hour;

  /// The whole picture in words.
  final String label;
  final VoidCallback? onTap;

  @override
  ConsumerState<GroupHill> createState() => _GroupHillState();
}

class _GroupHillState extends ConsumerState<GroupHill> with SingleTickerProviderStateMixin {
  late final _march = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  double _from = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _march.value = 1;
    } else if (_march.value == 0) {
      _march.forward();
    }
  }

  @override
  void didUpdateWidget(GroupHill old) {
    super.didUpdateWidget(old);
    if (old.day.number != widget.day.number || old.day.trek.id != widget.day.trek.id) {
      _from = 0;
    } else if (old.km != widget.km) {
      _from = old.km;
    } else {
      return;
    }
    Motion.reduced(context) ? _march.value = 1 : _march.forward(from: 0);
  }

  @override
  void dispose() {
    _march.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final hill = LayoutBuilder(
      builder: (context, box) {
        final ridge = DayRidge(widget.day, box.biggest);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _HillPainter(
                    ridge: ridge,
                    walkers: widget.walkers,
                    bare: widget.bare,
                    fromKm: _from,
                    toKm: widget.km,
                    march: _march,
                    light: Light.at(widget.hour, Air.clear),
                    palette: c,
                    flag: Type.caption.vary(weight: 700),
                  ),
                ),
              ),
            ),
            ..._labels(ridge),
          ],
        );
      },
    );
    return Pressable(onTap: widget.onTap, depth: .004, label: widget.label, child: hill);
  }

  /// Names along the foot of the hill: where they slept, what is next, and where
  /// they sleep tonight. When two would meet, the one further back gives way.
  List<Widget> _labels(DayRidge ridge) {
    final day = widget.day, times = widget.times, width = ridge.size.width;
    final next = widget.mark ?? day.after(widget.km);
    final showsNext = next != null && next != day.end;
    final box = math.min(118.0, (width - 2 * Space.gutter - 12) / (showsNext ? 3 : 2));
    Widget place(DayPoint point, {required double left, required TextAlign align}) => Positioned(
      left: left,
      width: box,
      top: ridge.size.height - ridge.floor + 20,
      child: _PlaceLabel(
        name: point.name,
        height: ref.altitude(point.altitudeM),
        time: point.km <= widget.km ? null : times?.about(point.km),
        align: align,
      ),
    );
    if (!day.walks) {
      return [place(day.end, left: (width - box) / 2, align: TextAlign.center)];
    }
    final endLeft = width - Space.gutter - box;
    final nextLeft = showsNext
        ? (ridge.xAt(next.km) - box / 2).clamp(Space.gutter, endLeft - box - 6)
        : null;
    return [
      if (nextLeft == null || nextLeft > Space.gutter + box + 6)
        place(day.start, left: Space.gutter, align: TextAlign.left),
      if (nextLeft != null) place(next!, left: nextLeft, align: TextAlign.center),
      place(day.end, left: endLeft, align: TextAlign.right),
    ];
  }
}

class _PlaceLabel extends StatelessWidget {
  const _PlaceLabel({
    required this.name,
    required this.height,
    required this.time,
    required this.align,
  });

  final String name;
  final String height;

  /// When they should get there. Null once they have been.
  final String? time;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: switch (align) {
      TextAlign.left => CrossAxisAlignment.start,
      TextAlign.right => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.center,
    },
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(name, maxLines: 1, style: Type.smallStrong.ink(context)),
      ),
      // With large letters there is room for one line more, and when to be there
      // matters more than how high it is.
      for (final line in [
        if (time == null || MediaQuery.textScalerOf(context).scale(1) < 1.15) height,
        if (time != null) 'about $time',
      ])
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(line, maxLines: 1, style: Type.caption.soft(context)),
        ),
    ],
  );
}

class _HillPainter extends CustomPainter {
  _HillPainter({
    required this.ridge,
    required this.walkers,
    required this.bare,
    required this.fromKm,
    required this.toKm,
    required this.march,
    required this.light,
    required this.palette,
    required this.flag,
  }) : super(repaint: march);

  final DayRidge ridge;
  final List<Walker> walkers;
  final int bare;
  final double fromKm, toKm;
  final Animation<double> march;
  final Light light;
  final Palette palette;
  final TextStyle flag;

  static const _stone = Size(15, 20);

  /// As many as fit beside the start. The words have the exact number.
  static const _bareShown = 5;

  /// Shoulder to shoulder, in camp.
  static const _close = 8.5;

  /// In single file, on the way.
  double get _apart =>
      math.min(14, ridge.size.width * .46 / math.max(1, walkers.length - 1)).toDouble();

  TrailDay get day => ridge.day;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(ridge.ground, Paint()..color = palette.ground);
    if (day.walks) _paintWay(canvas);
    if (!day.isLast) _paintCamp(canvas);
    for (var i = math.min(bare, _bareShown) - 1; i >= 0; i--) {
      _paintStone(canvas, ridge.xAt(0) - 12 - i * 6.5, null);
    }
    // From the back of the file to the front, so that each one stands half in
    // front of the next.
    for (var i = walkers.length - 1; i >= 0; i--) {
      final walk = _walked(i + 1);
      _paintStone(canvas, _place(i + 1, walk), Role.member.cap, hop: _hop(i + 1, walk));
    }
    final walk = _walked(0);
    _paintStone(canvas, _place(0, walk), Role.leader.cap, hop: _hop(0, walk), tall: 1.18);
    _paintFlags(canvas);
  }

  /// How far person [i] has got, from 0 to 1. The front sets off first.
  double _walked(int i) {
    final lag = .24 / math.max(1, walkers.length);
    return Motion.cross.transform(clamp01((march.value - i * lag) / (1 - walkers.length * lag)));
  }

  double _place(int i, double walk) => lerp(_slot(i, fromKm), _slot(i, toKm), walk);

  /// Small steps while they move, none once they stand.
  double _hop(int i, double walk) {
    if (walk <= 0 || walk >= 1) return 0;
    return (math.sin(_place(i, walk) * .42 + i * 1.7)).abs() * 2.6 * math.sin(walk * math.pi);
  }

  /// Where person [i] stands with the front of the group at [km].
  double _slot(int i, double km) {
    final last = walkers.length;
    if (!day.walks) return ridge.xAt(0) + (last / 2 - i) * _close * 1.3;
    final start = ridge.xAt(0), inCamp = km <= 0 || km >= day.km;
    final front = math.max(start + last * _close, ridge.xAt(km) - (km >= day.km ? 14 : 0));
    return math.max(start + (last - i) * _close, front - i * (inCamp ? _close : _apart));
  }

  void _paintWay(Canvas canvas) {
    final done = Paint()
      ..color = palette.sun
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final km = lerp(fromKm, toKm, _walked(0));
    if (km > 0) canvas.drawPath(ridge.line(0, math.min(km, day.km)), done);
    for (final point in day.points.skip(1)) {
      if (point.km <= km || point.km >= day.km) continue;
      final at = ridge.at(point.km);
      canvas
        ..drawCircle(at, 4, Paint()..color = palette.ground)
        ..drawCircle(at, 2.6, Paint()..color = palette.ink);
    }
  }

  void _paintCamp(Canvas canvas) {
    if (day.end.kind == WaypointKind.village) return;
    final x = ridge.xAt(day.km) + (day.walks ? 6 : walkers.length * _close * .8 + 20);
    for (final (dx, width, color) in const [
      (19.0, 17.0, Color(0xFF2E7FB8)),
      (0.0, 22.0, Color(0xFFE2702F)),
    ]) {
      Landmarks.tent(canvas, light, Offset(x + dx, ridge.yAt(x + dx) + 1.5), width, color, 0);
    }
  }

  void _paintStone(Canvas canvas, double x, Color? cap, {double hop = 0, double tall = 1}) {
    final width = _stone.width * tall, height = _stone.height * tall;
    final foot = Offset(x, ridge.yAt(x) + 2 - hop);
    final body = Rect.fromLTWH(foot.dx - width / 2, foot.dy - height, width, height);
    final shape = const StoneBorder(foot: 2).getOuterPath(body);
    final bare = palette.night ? const Color(0xFF31434F) : const Color(0xFFC9D2D5);
    final rim = Paint()
      ..color = (palette.night ? const Color(0xFF071219) : StonePaint.inkSoft).withValues(
        alpha: .55,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    canvas
      ..save()
      ..clipPath(shape)
      ..drawRect(body, Paint()..color = cap == null ? bare : StonePaint.white);
    if (cap != null) {
      canvas.drawRect(
        Rect.fromLTWH(body.left, body.top, width, height * .44),
        Paint()..color = cap,
      );
    }
    canvas
      ..restore()
      ..drawPath(shape, rim);
  }

  void _paintFlags(Canvas canvas) {
    final pole = Paint()
      ..color = palette.night ? const Color(0xFFE8EEF1) : StonePaint.ink
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    var raised = 0;
    for (final (i, walker) in walkers.indexed) {
      if (!walker.flagged) continue;
      final x = _place(i + 1, _walked(i + 1));
      final foot = Offset(x, ridge.yAt(x) - _stone.height + 2);
      final name = TextPainter(
        text: TextSpan(
          text: walker.name.split(' ').first,
          style: flag.copyWith(color: palette.night ? const Color(0xFF2A0A10) : Colors.white),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // On a short phone the words of the header come down to here.
      final isNamed = ridge.size.height > 230;
      final height = name.height + 5, width = isNamed ? name.width + 18 : 20.0;
      // One flag over the other when people stand close.
      final top = foot.dy - 12 - height - raised * (height + 3);
      // It flies towards the middle of the picture, where there is room.
      final way = x > ridge.size.width / 2 ? -1.0 : 1.0;
      canvas
        ..drawLine(foot, Offset(x, top - 1), pole)
        ..drawPath(
          Path()
            ..moveTo(x, top)
            ..lineTo(x + way * width, top)
            ..lineTo(x + way * (width - 6), top + height / 2)
            ..lineTo(x + way * width, top + height)
            ..lineTo(x, top + height)
            ..close(),
          Paint()..color = palette.danger,
        );
      if (isNamed) name.paint(canvas, Offset(way > 0 ? x + 6 : x - name.width - 6, top + 2.5));
      name.dispose();
      raised++;
    }
  }

  @override
  bool shouldRepaint(_HillPainter old) =>
      old.ridge.day != day ||
      old.ridge.size != ridge.size ||
      old.walkers != walkers ||
      old.bare != bare ||
      old.fromKm != fromKm ||
      old.toKm != toKm ||
      old.palette != palette ||
      old.light != light;
}
