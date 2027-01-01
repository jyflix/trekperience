import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'balanced.dart';

/// People as milestones along a hill road that winds down to your feet.
///
/// The road lays itself from the ridge downwards and each stone is planted as
/// it passes. Pick one and it leans towards you while the rest steps back.
class PeopleRoad extends StatefulWidget {
  const PeopleRoad({
    required this.people,
    required this.allow,
    required this.onPick,
    this.height = 0,
    super.key,
  });

  /// Nearest first.
  final List<AppUser> people;

  /// Asked when a stone is tapped, before anything moves.
  final Future<bool> Function(AppUser user) allow;

  /// Runs once the stone has leaned forward and the rest has cleared.
  final ValueChanged<AppUser> onPick;

  /// The room to fill. Large text may need more.
  final double height;

  @override
  State<PeopleRoad> createState() => _PeopleRoadState();
}

class _PeopleRoadState extends State<PeopleRoad> with TickerProviderStateMixin {
  late final _arrive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _clear = AnimationController(vsync: this, duration: const Duration(milliseconds: 430));
  String? _picked;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrive.isDismissed) Motion.reduced(context) ? _arrive.value = 1 : _arrive.forward();
  }

  @override
  void dispose() {
    _arrive.dispose();
    _clear.dispose();
    super.dispose();
  }

  Future<void> _pick(AppUser user) async {
    if (_picked != null || !await widget.allow(user) || !mounted) return;
    setState(() => _picked = user.id);
    Haptics.land();
    if (!Motion.reduced(context)) {
      await _clear.forward().orCancel.catchError((_) {});
      if (!mounted) return;
    }
    widget.onPick(user);
  }

  @override
  Widget build(BuildContext context) {
    final far = widget.people.reversed.toList();
    final shares = [for (var i = 0; i < far.length; i++) math.pow(1.17, i).toDouble()];
    final whole = shares.fold(0.0, (a, b) => a + b);
    final tall = math.max(widget.height, 410.0);
    return Column(
      children: [
        for (final (i, user) in far.indexed)
          // Read out from the nearest to the furthest.
          Semantics(
            sortKey: OrdinalSortKey((far.length - i).toDouble()),
            child: _Stop(
              user: user,
              left: (far.length - 1 - i).isEven,
              near: far.length == 1 ? 1 : i / (far.length - 1),
              last: i == far.length - 1,
              height: tall * shares[i] / whole,
              arrive: _arrive,
              order: i,
              clear: _clear,
              picked: _picked == user.id,
              onTap: () => _pick(user),
            ),
          ),
      ],
    );
  }
}

const _dayRoad = Color(0xFFBAC5CC), _dayLine = Color(0xFFFFFFFF);
const _nightRoad = Color(0xFF253743), _nightLine = Color(0xFF7E92A0);

/// One bend of the road with its stone on the outside and the words inside.
class _Stop extends StatelessWidget {
  const _Stop({
    required this.user,
    required this.left,
    required this.near,
    required this.last,
    required this.height,
    required this.arrive,
    required this.order,
    required this.clear,
    required this.picked,
    required this.onTap,
  });

  final AppUser user;
  final bool left;

  /// 0 at the ridge, 1 at our feet.
  final double near;
  final bool last;
  final double height;
  final Animation<double> arrive;

  /// Counted from the ridge. Each stretch of road starts where the one before
  /// it ends, and its stone is planted once the road has come past.
  final int order;
  final Animation<double> clear;
  final bool picked;
  final VoidCallback onTap;

  /// How much of the arrival one stretch of road takes.
  static const _stretch = .145;

  static final _spring = SpringSimulation(
    SpringDescription.withDurationAndBounce(
      duration: const Duration(milliseconds: 900),
      bounce: .3,
    ),
    0,
    1,
    0,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final wide = MediaQuery.sizeOf(context).width;
    final crowded = MediaQuery.textScalerOf(context).scale(10) > 12;
    final stone = math.min(height * .70, wide * .2);
    final bend = _Bend(wide: wide, near: near, left: left, stone: stone);
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            text: user.role.label,
            style: Type.heading.ink(context),
            children: [TextSpan(text: '  ${user.firstName}', style: Type.small.soft(context))],
          ),
          textAlign: left ? TextAlign.start : TextAlign.end,
        ),
        const SizedBox(height: 1),
        Balanced(
          child: Text(
            user.role.blurb,
            style: Type.small.soft(context),
            textAlign: left ? TextAlign.start : TextAlign.end,
          ),
        ),
        if (user.suspended)
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Tag('Account paused', tone: Tone.warn, icon: Icons.pause_rounded),
          ),
      ],
    );
    final mark = RoadStone(
      cap: user.role.cap,
      width: stone,
      seed: user.role.index + 2,
      child: Text(
        user.initials,
        textScaler: TextScaler.noScaling,
        style: Type.figure(stone * .36).copyWith(color: StonePaint.ink),
      ),
    );
    return Pressable(
      onTap: onTap,
      depth: .03,
      focusRadius: Corners.controlAll,
      label:
          'Look around as ${user.firstName}, ${user.role.label}. ${user.role.blurb}'
          '${user.suspended ? '. This account is paused' : ''}',
      child: AnimatedBuilder(
        animation: Listenable.merge([arrive, clear]),
        builder: (_, _) {
          final laid = clamp01(arrive.value / _stretch - order);
          final t = clamp01((arrive.value - (order + .5) * _stretch) / .30);
          final planted = t >= 1 ? 1.0 : _spring.x(t * .9);
          final said = Motion.ascend.transform(clamp01(t * 1.3 - .3));
          final gone = Motion.cross.transform(clear.value);
          final lean = picked ? Curves.easeInOut.transform(clear.value) : 0.0;
          final rest = picked ? 1.0 : 1 - gone;
          return CustomPaint(
            painter: _BendPainter(
              bend,
              // The first stretch starts on the crest of the ridge, and the
              // last one runs on under whatever is below.
              lead: order == 0 ? 18 : 1,
              tail: last ? 40 : 1,
              laid: laid,
              road: Color.lerp(c.night ? _nightRoad : _dayRoad, c.ground, gone)!,
              line: Color.lerp(c.night ? _nightLine : _dayLine, c.ground, gone)!,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Row(
                textDirection: left ? TextDirection.ltr : TextDirection.rtl,
                children: [
                  SizedBox(width: bend.margin),
                  Opacity(
                    opacity: clamp01(rest * planted * 1.6),
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .0022)
                        ..rotateX(-.62 * lean)
                        ..scaleByDouble(
                          planted * (1 + .22 * lean),
                          planted * (1 + .22 * lean),
                          1,
                          1,
                        ),
                      child: mark,
                    ),
                  ),
                  SizedBox(width: bend.gap),
                  Expanded(
                    child: Padding(
                      padding: crowded
                          ? const EdgeInsets.symmetric(vertical: 30)
                          : const EdgeInsets.only(top: 4, bottom: 10),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Align(
                          alignment: left ? Alignment.centerLeft : Alignment.centerRight,
                          child: Opacity(
                            opacity: said * (1 - gone),
                            child: Transform.translate(
                              offset: Offset((left ? 18 : -18) * (1 - said), 0),
                              child: words,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.gutter),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Where the road runs inside one stop. It enters and leaves in the middle, so
/// that every stop joins the next however tall its text makes it.
class _Bend {
  const _Bend({required this.wide, required this.near, required this.left, required this.stone});

  final double wide;
  final double near;
  final bool left;
  final double stone;

  /// The road needs this much height to swing from the middle to the side.
  static const _reach = 62.0;

  /// Things far away sit closer to the middle.
  double get _scale => lerp(.60, 1, near);

  double widthAt(double u) => wide * .012 * math.pow(11, near * .8 + u * .2);

  double get _half => widthAt(.5) / 2;
  double get _swing =>
      math.min(wide * .19 * _scale, wide / 2 - Space.gutter - stone - 8 - widthAt(.5) / 2);

  /// From the edge of the screen to the stone.
  double get margin => math.max(Space.gutter, wide / 2 - _swing - _half - 8 - stone);

  /// From the stone across the road to the words.
  double get gap => 8 + _half * 2 + 12;

  Offset at(double y, double height) {
    final near = math.min(y, height - y) / math.min(height / 2, _reach);
    final out = math.sin(math.pi / 2 * math.sin(math.pi / 2 * math.min(near, 1))) * _swing;
    return Offset(wide / 2 + (left ? -out : out), y);
  }
}

class _BendPainter extends CustomPainter {
  _BendPainter(
    this.bend, {
    required this.lead,
    required this.tail,
    required this.laid,
    required this.road,
    required this.line,
  });

  final _Bend bend;

  /// How far the road runs on above and below the stop.
  final double lead;
  final double tail;

  /// How much of it is there, from the top down.
  final double laid;
  final Color road;
  final Color line;

  /// How flat the ground lies: 1 from straight above, 0 at eye level.
  static const _tilt = .42;

  @override
  void paint(Canvas canvas, Size size) {
    if (laid <= 0) return;
    final h = size.height;
    Offset side(double y, double share) {
      final a = bend.at(y - 1, h), b = bend.at(y + 1, h);
      // Two stretches rarely meet at quite the same angle, so near a joint
      // both turn to one they have agreed on.
      final inward = y < h / 2 ? -1 : 1;
      final own = smoothstep(0, 22, math.min(y, h - y));
      final slope = lerp(2.1 * inward * (bend.left ? 1 : -1), (b.dx - a.dx) / 2, own);
      final d = Offset(slope, 1 / _tilt);
      final n = Offset(-d.dy, d.dx) / d.distance * bend.widthAt(y / h) / 2 * share;
      return bend.at(y, h) + Offset(n.dx, n.dy * _tilt);
    }

    final foot = lerp(-lead, h + tail, laid);
    final steps = math.max(8, ((foot + lead) / 4).ceil());
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final y = lerp(-lead, foot, i / steps);
      left.add(side(y, 1));
      right.add(side(y, -1));
    }
    canvas
      ..save()
      // Flat on the crest. Elsewhere the ends are cut along the joint.
      ..clipRect(Rect.fromLTRB(0, lead > 1 ? -lead : -40, size.width, h + tail + 40))
      ..drawPath(Path()..addPolygon([...left, ...right.reversed], true), Paint()..color = road);
    final paint = Paint()..color = line;
    for (var k = 0; k < 5; k++) {
      final from = (k + .30) / 5 * h, to = (k + .72) / 5 * h;
      if (to > foot) break;
      canvas.drawPath(
        Path()..addPolygon([
          for (var i = 0; i <= 4; i++) side(lerp(from, to, i / 4), .09),
          for (var i = 4; i >= 0; i--) side(lerp(from, to, i / 4), -.09),
        ], true),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BendPainter old) =>
      old.laid != laid ||
      old.road != road ||
      old.line != line ||
      old.lead != lead ||
      old.tail != tail ||
      old.bend.wide != bend.wide ||
      old.bend.stone != bend.stone;
}
