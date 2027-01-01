import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/map/india_map.dart';
import '../../core/map/india_shapes.dart' show indiaFrameHeight, indiaFrameWidth;
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'beacons.dart';
import 'desk_data.dart';
import 'running_time.dart';

/// Everything that is open, where it is happening.
///
/// The names stand out at sea and over the empty land to the north-east, tied
/// to their lights by a line. Nothing is open on most days: then the sea says
/// how long it has been quiet.
class DeskMap extends StatelessWidget {
  const DeskMap(this.open, {required this.last, super.key});

  /// In the order of [byDeskOrder].
  final List<Incident> open;

  /// The latest one of all, for the quiet days.
  final Incident? last;

  static const _padding = EdgeInsets.all(10);

  @override
  Widget build(BuildContext context) {
    final placed = [
      for (final incident in open)
        if (incident.hasPosition) incident,
    ];
    final lost = open.length - placed.length;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 480),
            child: AspectRatio(
              aspectRatio: indiaFrameWidth / indiaFrameHeight,
              child: LayoutBuilder(
                builder: (context, box) {
                  final frame = _Frame(box.biggest, _padding);
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: IndiaMap(
                          interactive: false,
                          padding: _padding,
                          semanticLabel: placed.isEmpty
                              ? 'Map of India. Nothing is open.'
                              : 'Map of India with ${Format.plural(placed.length, 'open incident')}.',
                        ),
                      ),
                      if (open.isEmpty)
                        _Quiet(frame: frame, last: last)
                      else
                        _Signals(frame: frame, incidents: placed),
                    ],
                  );
                },
              ),
            ),
          ),
          if (lost > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                lost == 1
                    ? 'One is not on the map: it came without a position.'
                    : '$lost are not on the map: they came without a position.',
                style: Type.small.soft(context),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

/// Turns places into points on screen, the way [IndiaMap] does when it shows
/// the whole country.
class _Frame {
  _Frame(this.size, this.padding);

  final Size size;
  final EdgeInsets padding;

  double get _fit => math.min(
    (size.width - padding.horizontal) / indiaFrameWidth,
    (size.height - padding.vertical) / indiaFrameHeight,
  );

  /// From the map's own units.
  Offset of(double x, double y) =>
      padding.deflateRect(Offset.zero & size).center +
      Offset(x - indiaFrameWidth / 2, y - indiaFrameHeight / 2) * _fit;

  Offset at(double lat, double lng) {
    final p = IndiaGeometry.project(lat, lng);
    return of(p.dx, p.dy);
  }
}

/// How long it has been quiet, written over the empty corner of the map.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.frame, required this.last});

  final _Frame frame;
  final Incident? last;

  @override
  Widget build(BuildContext context) => Positioned(
    left: frame.of(306, 0).dx,
    right: 0,
    top: frame.of(0, 14).dy,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (last case final last?) ...[
          Since(last.createdAt, style: Type.figure(44, weight: 660).ink(context)),
          const SizedBox(height: 4),
          Text(
            'since the last incident',
            style: Type.small.soft(context),
            textAlign: TextAlign.end,
          ),
        ] else
          Text('No incidents so far', style: Type.heading.ink(context), textAlign: TextAlign.end),
      ],
    ),
  );
}

/// The lights, and the names of the first few.
class _Signals extends StatefulWidget {
  const _Signals({required this.frame, required this.incidents});

  final _Frame frame;
  final List<Incident> incidents;

  @override
  State<_Signals> createState() => _SignalsState();
}

class _SignalsState extends State<_Signals> with SingleTickerProviderStateMixin {
  /// Comes in once the country has been drawn.
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final _light = CurvedAnimation(parent: _in, curve: const Interval(.42, .6));
  late final _line = CurvedAnimation(
    parent: _in,
    curve: const Interval(.56, 1, curve: Motion.cross),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _in.value = 1;
    } else if (_in.value == 0) {
      _in.forward();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    _line.dispose();
    _in.dispose();
    super.dispose();
  }

  /// Where a name can stand without covering land: two places in the corner
  /// above the north-east, two in the Bay of Bengal. Each name goes to the free
  /// one nearest to its light.
  List<_Sign> _place(BuildContext context) {
    final f = widget.frame;
    final scaler = MediaQuery.textScalerOf(context);
    final height = math.max(46.0, scaler.scale(13.5) * 1.3 + scaler.scale(12) * 1.2 + 12);
    final north = Offset(f.of(338, 0).dx, f.of(0, 0).dy),
        bay = Offset(f.of(398, 0).dx, f.of(0, 418).dy);
    final free = [
      for (final corner in [north, bay])
        for (final row in const [0, 1])
          // On a small map the second name in the north would lie on Arunachal.
          if (corner == bay || row == 0 || (row + 1) * (height + 8) - 8 <= f.of(0, 196).dy)
            corner + Offset(0, row * (height + 8)),
    ];
    final signs = <_Sign>[];
    for (final incident in widget.incidents.take(free.length)) {
      final light = f.at(incident.lat!, incident.lng!);
      double away(Offset corner) => (corner + Offset(0, height / 2) - light).distance;
      final corner = free.reduce((a, b) => away(a) <= away(b) ? a : b);
      free.remove(corner);
      final width = _Name.widthOf(incident, scaler);
      signs.add(
        _Sign(
          incident,
          light,
          corner & Size(math.min(width, f.size.width - corner.dx), height),
          beaconColor(incident, context.palette),
        ),
      );
    }
    return signs;
  }

  @override
  Widget build(BuildContext context) {
    final signs = _place(context);
    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _LinePainter(signs, _line))),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _light,
                child: BeaconLayer([
                  for (final incident in widget.incidents)
                    (at: widget.frame.at(incident.lat!, incident.lng!), incident: incident),
                ]),
              ),
            ),
          ),
          for (final incident in widget.incidents.reversed)
            Positioned.fromRect(
              rect: Rect.fromCenter(
                center: widget.frame.at(incident.lat!, incident.lng!),
                width: 48,
                height: 48,
              ),
              child: ExcludeSemantics(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push(Routes.incident(incident.id)),
                ),
              ),
            ),
          for (final sign in signs)
            Positioned.fromRect(
              rect: sign.name,
              child: FadeTransition(opacity: _line, child: _Name(sign)),
            ),
        ],
      ),
    );
  }
}

/// A name on the map and the light it belongs to.
class _Sign {
  const _Sign(this.incident, this.light, this.name, this.color);

  final Incident incident;
  final Offset light;
  final Rect name;
  final Color color;

  /// The line runs along the side that faces the light, so that it never has to
  /// cross the letters.
  bool get hangs => name.center.dy > light.dy;

  double get rule => hangs ? name.top : name.bottom;

  /// Where the way from the light meets that line.
  Offset get joint => Offset(light.dx.clamp(name.left, name.right), rule);
}

class _Name extends StatelessWidget {
  const _Name(this.sign);

  final _Sign sign;

  static final _first = Type.smallStrong;
  static final _second = Type.caption.vary(width: 88);

  static String _text(Incident incident) =>
      '${incident.isDrill ? 'Drill: ' : ''}${incident.reporterName}';

  /// Room for both lines. The clock is measured at its widest, so that the
  /// line does not twitch every second.
  static double widthOf(Incident incident, TextScaler scaler) {
    var width = 0.0;
    for (final (text, style) in [
      (_text(incident), _first),
      ('23 h 59 min, ${incident.status.short}', _second),
    ]) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      width = math.max(width, painter.width);
      painter.dispose();
    }
    return width + 4;
  }

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.push(Routes.incident(sign.incident.id)),
    depth: .04,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: sign.hangs ? Alignment.topLeft : Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_text(sign.incident), style: _first.ink(context)),
            Since(
              sign.incident.createdAt,
              after: ', ${sign.incident.status.short}',
              style: _second.tint(sign.color),
            ),
          ],
        ),
      ),
    ),
  );
}

/// From each light to its name, and along it.
class _LinePainter extends CustomPainter {
  _LinePainter(this.signs, this.drawn) : super(repaint: drawn);

  final List<_Sign> signs;
  final Animation<double> drawn;

  @override
  void paint(Canvas canvas, Size size) {
    final way = clamp01(drawn.value * 2), along = clamp01(drawn.value * 2 - 1);
    for (final sign in signs) {
      final pen = Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = sign.color;
      canvas.drawLine(sign.light, Offset.lerp(sign.light, sign.joint, way)!, pen);
      if (along == 0) continue;
      canvas.drawLine(
        Offset(lerp(sign.joint.dx, sign.name.left, along), sign.rule),
        Offset(lerp(sign.joint.dx, sign.name.right, along), sign.rule),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.signs != signs;
}
