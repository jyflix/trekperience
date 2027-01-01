import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'incident_words.dart';

/// A light on the hill: an incident, and the few letters on its flag.
typedef Beacon = ({Incident incident, String flag});

/// The trek as one slope from its lowest place to its highest, with a light
/// where somebody needs help and a party that climbs towards it.
///
/// Nobody knows where on the route an incident is, only how high. So the hill is
/// drawn by height alone and says nothing about the way: left is low, right is
/// high. Help stands at the foot once it is seen, is on the slope when it is on
/// the way, and reaches the light when it is over. Opening the page tells the
/// story so far.
///
/// Made for the foot of a scene, like the hill on the Today page: see-through
/// above its line, page-coloured below.
class IncidentHill extends StatefulWidget {
  const IncidentHill({
    required this.trek,
    required this.beacons,
    required this.height,
    required this.label,
    this.showsHelp = true,
    super.key,
  });

  final Trek trek;

  /// The most pressing first.
  final List<Beacon> beacons;

  /// Writes a height in the unit this person chose.
  final String Function(int metres) height;

  /// The whole picture in words.
  final String label;

  /// Whether help walks up to the first light.
  final bool showsHelp;

  @override
  State<IncidentHill> createState() => _IncidentHillState();
}

class _IncidentHillState extends State<IncidentHill> with TickerProviderStateMixin {
  /// How far help has come, in steps of [IncidentStatus].
  late final _story = AnimationController.unbounded(vsync: this, value: 0);
  late final _rings = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  bool _told = false;

  /// Lights go on and flags unfurl, on opening and whenever there is a new one.
  late final _kindle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  double get _goal =>
      widget.beacons.isEmpty ? 0 : widget.beacons.first.incident.status.index.toDouble();

  bool get _burns => widget.beacons.any((beacon) => beacon.incident.isOpen);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(IncidentHill old) {
    super.didUpdateWidget(old);
    final known = {for (final beacon in old.beacons) beacon.incident.id};
    if (widget.beacons.any((beacon) => !known.contains(beacon.incident.id))) _kindle.value = 0;
    _sync();
  }

  void _sync() {
    final still = Motion.reduced(context);
    if (still) {
      _story.value = _goal;
    } else if (_story.value != _goal && !(_told && _story.isAnimating)) {
      final steps = (_goal - _story.value).abs();
      _story.animateTo(
        _goal,
        duration: Duration(milliseconds: 900 + (700 * steps).round()),
        curve: Motion.cross,
      );
    }
    _told = true;
    if (still) {
      _kindle.value = 1;
    } else if (_kindle.value == 0 && widget.beacons.isNotEmpty) {
      _kindle.forward();
    }
    final run = _burns && !still;
    if (run && !_rings.isAnimating) _rings.repeat();
    if (!run && _rings.isAnimating) _rings.stop();
  }

  @override
  void dispose() {
    _story.dispose();
    _rings.dispose();
    _kindle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Of two places at the same height the first one on the way.
    final places = widget.trek.waypoints;
    final low = places.reduce((a, b) => b.altitudeM < a.altitudeM ? b : a);
    final high = places.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a);
    return Semantics(
      label: widget.label,
      image: true,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final slope = Slope(
            box.biggest,
            seed: widget.trek.scene.seed,
            heights: [
              low.altitudeM,
              high.altitudeM,
              for (final beacon in widget.beacons) ?beacon.incident.altitudeM,
            ],
          );
          Widget end(Waypoint place, {required bool left}) => Positioned(
            left: left ? Space.gutter : null,
            right: left ? null : Space.gutter,
            width: (box.maxWidth - 2 * Space.gutter - 12) / 2,
            top: box.maxHeight - Slope.floor + 18,
            child: _End(
              // "Tyrna (return)" is still Tyrna.
              name: place.name.replaceAll(RegExp(r'\s*\([^)]*\)$'), ''),
              height: widget.height(place.altitudeM),
              align: left ? Alignment.centerLeft : Alignment.centerRight,
            ),
          );
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _SlopePainter(
                      slope: slope,
                      beacons: widget.beacons,
                      story: _story,
                      rings: _rings,
                      kindle: _kindle,
                      c: context.palette,
                      showsHelp: widget.showsHelp,
                      still: Motion.reduced(context),
                    ),
                  ),
                ),
              ),
              end(low, left: true),
              if (low.altitudeM != high.altitudeM) end(high, left: false),
            ],
          );
        },
      ),
    );
  }
}

class _End extends StatelessWidget {
  const _End({required this.name, required this.height, required this.align});

  final String name;
  final String height;
  final Alignment align;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: align == Alignment.centerLeft
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.end,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: align,
        child: Text(name, maxLines: 1, style: Type.smallStrong.ink(context)),
      ),
      Text(height, maxLines: 1, style: Type.caption.soft(context)),
    ],
  );
}

/// The hill itself: a height gives a place on its line.
class Slope {
  Slope(this.size, {required List<int> heights, required this.seed})
    : _low = heights.reduce(math.min),
      _range = math.max(heights.reduce(math.max) - heights.reduce(math.min), 150);

  final Size size;
  final int seed;
  final int _low, _range;

  /// Kept free under the line, for the names.
  static const floor = 62.0;
  static const _side = 44.0;
  static const _head = 62.0;

  double shareOf(int altitudeM) => clamp01((altitudeM - _low) / _range);

  double xAt(double share) => lerp(_side, size.width - _side, share);

  double yAt(double x) {
    final u = (x - _side) / (size.width - 2 * _side), along = clamp01(u);
    final relief = size.height - floor - _head;
    final rise = along + math.sin(along * math.pi * 2 + math.pi) * .09;
    final rough = math.sin(x * .17 + seed) * .9 + math.sin(x * .061 + seed * 2) * 1.8;
    // Past the top the ground falls away again.
    final past = math.max(0.0, x - (size.width - _side));
    return size.height - floor - relief * rise + rough + past * .34;
  }

  Offset at(double share) => Offset(xAt(share), yAt(xAt(share)));

  late final Path ground = line(-2, size.width + 2)
    ..lineTo(size.width + 2, size.height + 2)
    ..lineTo(-2, size.height + 2)
    ..close();

  Path line(double from, double to) {
    final path = Path()..moveTo(from, yAt(from));
    for (var x = from + 3; x < to; x += 3) {
      path.lineTo(x, yAt(x));
    }
    return path..lineTo(to, yAt(to));
  }
}

class _SlopePainter extends CustomPainter {
  _SlopePainter({
    required this.slope,
    required this.beacons,
    required this.story,
    required this.rings,
    required this.kindle,
    required this.c,
    required this.showsHelp,
    required this.still,
  }) : super(repaint: Listenable.merge([story, rings, kindle]));

  final Slope slope;
  final List<Beacon> beacons;
  final Animation<double> story, rings, kindle;
  final Palette c;
  final bool showsHelp;
  final bool still;

  static const _party = 3;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(slope.ground, Paint()..color = c.ground);
    if (beacons.isEmpty) return;
    if (showsHelp) _paintHelp(canvas, beacons.first.incident);
    final over = showsHelp ? clamp01(story.value - 2) : 0.0;
    final lights = [
      for (final beacon in beacons.reversed)
        if (beacon.incident.altitudeM case final height?)
          (beacon: beacon, at: slope.at(slope.shareOf(height))),
    ];
    for (final light in lights) {
      _paintBeacon(canvas, light.beacon.incident, light.at, over: over);
    }
    // The flags fly over every light, each on a pole of its own height.
    for (final (i, light) in lights.indexed) {
      _paintPole(
        canvas,
        light.beacon,
        light.at,
        over: over,
        stacked: i,
        isCrowded: lights.any((other) => (other.at.dx - light.at.dx - 50).abs() < 50),
      );
    }
  }

  void _paintHelp(Canvas canvas, Incident incident) {
    final height = incident.altitudeM, at = story.value;
    final seen = clamp01(at);
    if (height == null || seen <= 0) return;
    final foot = slope.xAt(0) - 12, light = slope.xAt(slope.shareOf(height));
    // In the picture they stop a little short until somebody says it is over.
    final near = math.max(foot, light - 15);
    final way = at <= 1
        ? 0.0
        : at <= 2
        ? (at - 1) * .6
        : .6 + (at - 2) * .4;
    final front = lerp(foot, near, way);
    if (front > foot + 2) {
      canvas.drawPath(
        slope.line(foot, front),
        Paint()
          ..color = c.sun
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    final cap = switch (incident.stepTo(IncidentStatus.responding)?.byRole ??
        incident.stepTo(IncidentStatus.acknowledged)?.byRole) {
      final role? => role.cap,
      null => Role.leader.cap,
    };
    final walking = story.isAnimating && at > 1;
    for (var i = _party - 1; i >= 0; i--) {
      // Once seen, one of them is up. The others come when help sets off.
      final up = i == 0 ? seen : clamp01((at - 1) * 3 - i * .4);
      if (up <= 0) continue;
      final x = math.max(foot - i * 4, front - i * 11);
      final hop = walking ? math.sin(x * .42 + i * 1.7).abs() * 2.6 : 0.0;
      _paintStone(canvas, x, cap, up: Motion.ascend.transform(up), hop: hop);
    }
  }

  void _paintStone(Canvas canvas, double x, Color cap, {required double up, double hop = 0}) {
    const width = 16.0, height = 22.0;
    final foot = Offset(x, slope.yAt(x) + 2 - hop);
    final body = Rect.fromLTWH(foot.dx - width / 2, foot.dy - height * up, width, height);
    final shape = const StoneBorder(foot: 2).getOuterPath(body);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(body.left - 2, body.top - 2, body.right + 2, foot.dy))
      ..save()
      ..clipPath(shape)
      ..drawRect(body, Paint()..color = StonePaint.white)
      ..drawRect(Rect.fromLTWH(body.left, body.top, width, height * .44), Paint()..color = cap)
      ..restore()
      ..drawPath(
        shape,
        Paint()
          ..color = StonePaint.inkSoft.withValues(alpha: .6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .9,
      )
      ..restore();
  }

  double get _lit => Motion.ascend.transform(clamp01(kindle.value * 2.2));
  double get _unfurled => Motion.ascend.transform(clamp01(kindle.value * 1.8 - .8));

  static Offset _centreOn(Offset foot) => foot.translate(0, -7);

  void _paintBeacon(Canvas canvas, Incident incident, Offset foot, {required double over}) {
    final lit = _lit, centre = _centreOn(foot);
    if (lit <= 0 || over >= 1) return;
    _paintRings(canvas, centre, incident, (1 - over) * _unfurled);
    final r = 7.5 * (1 - over) * lit;
    canvas
      ..drawCircle(centre, r + 2.5 * lit, Paint()..color = c.surface)
      ..drawCircle(centre, r, Paint()..color = incident.color(c));
    if (!incident.isWaiting) canvas.drawCircle(centre, r * .42, Paint()..color = c.surface);
  }

  /// The pole starts at the light, or at the ground once the light is out.
  void _paintPole(
    Canvas canvas,
    Beacon beacon,
    Offset foot, {
    required double over,
    required int stacked,
    required bool isCrowded,
  }) {
    final lit = _lit, unfurled = _unfurled, centre = _centreOn(foot);
    if (lit <= 0) return;
    final top = centre.dy - (30 + stacked * 24) * lit;
    canvas.drawLine(
      Offset(centre.dx, lerp(centre.dy - 9, foot.dy, over)),
      Offset(centre.dx, top),
      Paint()
        ..color = c.night ? const Color(0xFFE8EEF1) : StonePaint.ink
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    if (beacon.flag.isEmpty || unfurled <= 0) return;
    _paintFlag(
      canvas,
      Offset(centre.dx, top),
      beacon.flag,
      Color.lerp(beacon.incident.color(c), c.good, over)!,
      out: unfurled,
      // Towards the middle of the picture, where there is room, and not over a
      // neighbour.
      way: centre.dx > slope.size.width / 2 || (isCrowded && centre.dx > 100) ? -1 : 1,
    );
  }

  /// Wider and faster the worse it is, and quieter once somebody has answered.
  void _paintRings(Canvas canvas, Offset at, Incident incident, double strength) {
    if (!incident.isOpen) return;
    final (waves, reach) = switch (incident.severity) {
      Severity.critical => (3, 62.0),
      Severity.high => (2, 50.0),
      Severity.medium || Severity.low => (1, 36.0),
    };
    final loud = (incident.isWaiting ? 1.0 : .45) * strength;
    final color = incident.color(c);
    for (var i = 0; i < waves; i++) {
      final t = still ? (i + 1) / (waves + 1) : (rings.value * 5 + i / waves) % 1;
      final r = 8 + (reach - 8) * Curves.easeOut.transform(t);
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 - 1.4 * t
        ..color = color.withValues(alpha: (1 - t) * .85 * loud);
      if (incident.isDrill) {
        for (var k = 0; k < 12; k++) {
          canvas.drawArc(
            Rect.fromCircle(center: at, radius: r),
            k * math.pi / 6,
            math.pi / 12,
            false,
            pen,
          );
        }
      } else {
        canvas
          ..drawCircle(at, r, Paint()..color = color.withValues(alpha: (1 - t) * .18 * loud))
          ..drawCircle(at, r, pen);
      }
    }
  }

  void _paintFlag(
    Canvas canvas,
    Offset top,
    String words,
    Color color, {
    required double out,
    required double way,
  }) {
    final text = TextPainter(
      text: TextSpan(
        text: words,
        style: Type.smallStrong.vary(weight: 700).copyWith(color: c.surface),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = text.width + 20, height = text.height + 6;
    canvas
      ..save()
      ..translate(top.dx, 0)
      ..scale(out, 1)
      ..translate(-top.dx, 0)
      ..drawPath(
        Path()
          ..moveTo(top.dx, top.dy - 1)
          ..lineTo(top.dx + way * width, top.dy - 1)
          ..lineTo(top.dx + way * (width - 7), top.dy - 1 + height / 2)
          ..lineTo(top.dx + way * width, top.dy - 1 + height)
          ..lineTo(top.dx, top.dy - 1 + height)
          ..close(),
        Paint()..color = color,
      );
    text
      ..paint(canvas, Offset(way > 0 ? top.dx + 7 : top.dx - text.width - 7, top.dy + 2))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SlopePainter old) =>
      old.slope.size != slope.size ||
      old.slope.seed != slope.seed ||
      old.beacons != beacons ||
      old.c != c ||
      old.still != still;
}

/// Puts a hill at the foot of a scene header, out of the margins a header keeps
/// there: to both edges of the screen, and down to the page.
class HillFoot extends StatelessWidget {
  const HillFoot({required this.height, required this.child, super.key});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      height: height,
      child: OverflowBox(
        minWidth: width,
        maxWidth: width,
        minHeight: height + 34,
        maxHeight: height + 34,
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }
}

/// Status bar icons that stay legible over [scene] at [hour].
SystemUiOverlayStyle sceneBars(SceneSpec scene, double hour) =>
    Light.at(hour, scene.air).wantsWhiteText
    ? TrailTheme.overScene
    : TrailTheme.overScene.copyWith(
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
      );
