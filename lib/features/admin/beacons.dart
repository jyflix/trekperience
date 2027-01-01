import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import 'desk_data.dart';

/// Where an incident shines on the map, and how.
typedef Beacon = ({Offset at, Incident incident});

/// The colour of an incident: red and amber for what is real, blue for drills.
Color beaconColor(Incident incident, Palette c) => incident.isDrill
    ? c.info
    : switch (incident.severity) {
        Severity.critical || Severity.high => c.danger,
        Severity.medium || Severity.low => c.warn,
      };

/// Lights that send out rings, faster and wider the worse it is.
///
/// Someone having answered takes the urgency out of them but not the light.
class BeaconLayer extends StatefulWidget {
  const BeaconLayer(this.beacons, {super.key});

  final List<Beacon> beacons;

  @override
  State<BeaconLayer> createState() => _BeaconLayerState();
}

class _BeaconLayerState extends State<BeaconLayer> with SingleTickerProviderStateMixin {
  /// A minute, because every ring's life goes into it a whole number of times.
  late final _minute = AnimationController(vsync: this, duration: const Duration(minutes: 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BeaconLayer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final run = widget.beacons.isNotEmpty && !Motion.reduced(context);
    if (run && !_minute.isAnimating) _minute.repeat();
    if (!run && _minute.isAnimating) _minute.stop();
  }

  @override
  void dispose() {
    _minute.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _BeaconPainter(
        widget.beacons,
        _minute,
        context.palette,
        still: Motion.reduced(context),
      ),
    ),
  );
}

class _BeaconPainter extends CustomPainter {
  _BeaconPainter(this.beacons, this.minute, this.c, {required this.still}) : super(repaint: minute);

  final List<Beacon> beacons;
  final Animation<double> minute;
  final Palette c;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = still ? .9 : minute.value * 60;
    // The most pressing one is painted last, on top.
    for (final beacon in beacons.reversed) {
      final incident = beacon.incident;
      final color = beaconColor(incident, c);
      final (life, rings, reach) = switch (incident.severity) {
        Severity.critical => (2.4, 3, 58.0),
        Severity.high => (2.4, 2, 44.0),
        Severity.medium => (3.0, 1, 34.0),
        Severity.low => (4.0, 1, 26.0),
      };
      final loud = incident.isUnanswered ? 1.0 : .5;
      for (var i = 0; i < rings; i++) {
        final t = (seconds / life + i / rings) % 1;
        final r = 9 + (reach - 9) * Curves.easeOut.transform(t);
        final pen = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 - 1.4 * t
          ..color = color.withValues(alpha: (1 - t) * .85 * loud);
        if (incident.isDrill) {
          _dashed(canvas, beacon.at, r, pen);
        } else {
          canvas
            ..drawCircle(
              beacon.at,
              r,
              Paint()..color = color.withValues(alpha: (1 - t) * .16 * loud),
            )
            ..drawCircle(beacon.at, r, pen);
        }
      }
      paintBeacon(canvas, beacon.at, 8, incident, c);
    }
  }

  @override
  bool shouldRepaint(_BeaconPainter old) =>
      old.beacons != beacons || old.c != c || old.still != still;
}

void _dashed(Canvas canvas, Offset at, double radius, Paint pen) {
  const dashes = 12;
  final box = Rect.fromCircle(center: at, radius: radius);
  for (var i = 0; i < dashes; i++) {
    canvas.drawArc(box, i * 2 * math.pi / dashes, math.pi / dashes, false, pen);
  }
}

/// The light itself: full while nobody has answered, a ring once somebody has,
/// and dashed for a drill.
void paintBeacon(Canvas canvas, Offset at, double radius, Incident incident, Palette c) {
  final color = beaconColor(incident, c);
  canvas.drawCircle(at, radius + 2.5, Paint()..color = c.surface);
  if (incident.isUnanswered) canvas.drawCircle(at, radius, Paint()..color = color);
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = radius * .42
    ..color = color;
  if (incident.isDrill) {
    _dashed(canvas, at, radius + (incident.isUnanswered ? radius * .5 : -radius * .2), pen);
  } else if (!incident.isUnanswered) {
    canvas
      ..drawCircle(at, radius * .8, pen)
      ..drawCircle(at, radius * .28, Paint()..color = color);
  }
}

/// The same light beside its line in the list, so that the two can be matched.
class BeaconMark extends StatelessWidget {
  const BeaconMark(this.incident, {super.key});

  final Incident incident;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(28), painter: _MarkPainter(incident, context.palette));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.incident, this.c);

  final Incident incident;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) =>
      paintBeacon(canvas, size.center(Offset.zero), 8, incident, c);

  @override
  bool shouldRepaint(_MarkPainter old) => old.incident != incident || old.c != c;
}
