import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/snug_text.dart';
import '../../core/ui/trail_mark.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'pass_ticket.dart';
import 'ticket_layout.dart';
import 'ticket_paper.dart';
import 'trip_words.dart';

/// The front of a pass: the place, the climb, and when and where to be.
class TicketFront extends ConsumerWidget {
  const TicketFront({
    required this.trip,
    required this.light,
    required this.stub,
    required this.sceneHeight,
    this.alive = true,
    this.drawn,
    super.key,
  });

  final Trip trip;
  final ValueListenable<double> light;
  final double stub;
  final double sceneHeight;

  final bool alive;

  /// How much of the climb is drawn, 0 to 1. By default it draws itself when
  /// the ticket appears.
  final Animation<double>? drawn;

  static const margin = 22.0;

  /// Kept free on the right of the stub for a stamp.
  static const stampRoom = 84.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trip(:batch, :trek, :booking) = trip;
    final leaderId = batch.leaderId;
    final leader = leaderId == null ? null : ref.watch(userByIdProvider(leaderId));
    return TicketPaper(
      stub: stub,
      light: light,
      seed: trek.scene.seed,
      child: TicketFace(
        pictureHeight: sceneHeight,
        picture: _Place(trek: trek, light: light, alive: alive),
        print: Padding(
          padding: const EdgeInsets.fromLTRB(margin, 4, margin, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Climb(trek, drawn: drawn),
              const SizedBox(height: 20),
              _FactRow(
                left: _Fact(label: batch.weekdays, value: batch.dates, big: true),
                right: _Fact(label: 'Report at', value: batch.reportTime, big: true),
              ),
              const SizedBox(height: 15),
              // The one thing nobody can do without on the morning, so it gets
              // all the room it takes.
              _Fact(label: 'Meet at', value: batch.meetingPoint),
              const SizedBox(height: 15),
              _Fact(label: 'Leader', value: leader?.name ?? 'To be named'),
            ],
          ),
        ),
        stub: SizedBox(
          height: stub,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(margin, 16, margin + stampRoom, 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SnugText(booking.code, style: Type.figure(25, weight: 680, width: 90).ink(context)),
                const SizedBox(height: 7),
                _Names(booking),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Names extends StatelessWidget {
  const _Names(this.booking);

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final others = booking.people.length - 1;
    final second = booking.people.firstWhere(
      (person) => person.name != booking.leadName,
      orElse: () => booking.people.first,
    );
    return Text.rich(
      TextSpan(
        text: booking.leadName,
        style: Type.smallStrong.ink(context),
        children: [
          if (others > 0)
            TextSpan(
              text: others == 1 ? '\nand ${second.name}' : '\nand $others more',
              style: Type.small.soft(context),
            ),
        ],
      ),
      maxLines: PassTicket.isLarge(context) ? 4 : 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => PassTicket.isLarge(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [left, const SizedBox(height: 15), right],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: left),
            const SizedBox(width: 10),
            Expanded(flex: 4, child: right),
          ],
        );
}

class _Place extends StatelessWidget {
  const _Place({required this.trek, required this.light, required this.alive});

  final Trek trek;
  final ValueListenable<double> light;
  final bool alive;

  @override
  Widget build(BuildContext context) {
    final white = Light.at(trek.scene.hour, trek.scene.air).wantsWhiteText;
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    // Clouds and snow are as white as the name, so something has to stand
    // between them.
    final behind = white ? const Color(0xFF06182A) : Colors.white;
    final shade = [
      Shadow(color: behind.withValues(alpha: .6), blurRadius: 14),
      Shadow(color: behind.withValues(alpha: .4), blurRadius: 3),
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          foregroundPainter: TicketSheen(light),
          child: Diorama(scene: trek.scene, alive: alive),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-.85, -.75),
              radius: 1.1,
              colors: [behind.withValues(alpha: .42), behind.withValues(alpha: 0)],
            ),
          ),
        ),
        Positioned(
          left: TicketFront.margin,
          right: TicketFront.margin,
          top: 18,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SnugText(
                      trek.name,
                      lines: 2,
                      style: Type.display.copyWith(color: ink, shadows: shade),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trek.devanagari,
                      style: Type.hindi(15, weight: 620).copyWith(color: ink, shadows: shade),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const TrailMark(height: 34),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          child: RidgeEdge(color: context.palette.surface, seed: trek.scene.seed),
        ),
      ],
    );
  }
}

/// From the meeting town to the top, with heights where an airline puts its
/// airports and the real climb drawn between them.
class _Climb extends ConsumerWidget {
  const _Climb(this.trek, {this.drawn});

  final Trek trek;
  final Animation<double>? drawn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = destinationOf(trek);
    final feet = ref.feet;
    Widget height(int metres, Alignment side) => Expanded(
      flex: 10,
      child: Align(
        alignment: side,
        child: _Height(metres, feet: feet),
      ),
    );
    Widget place(String name, TextAlign side) =>
        SnugText(name, lines: null, align: side, style: Type.smallStrong.soft(context));
    final from = place(shortPlaceName(trek.base.name), TextAlign.start);
    final top = place(shortPlaceName(to.name), TextAlign.end);
    return Semantics(
      container: true,
      label:
          'From ${trek.base.name}, ${ref.altitude(trek.base.altitudeM)}, '
          'to ${to.name}, ${ref.altitude(to.altitudeM)}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              height(trek.base.altitudeM, Alignment.topLeft),
              Expanded(
                flex: 9,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 6, 0),
                  child: SizedBox(
                    height: 44,
                    child: switch (drawn) {
                      final drawn? => AnimatedBuilder(
                        animation: drawn,
                        builder: (context, _) => _line(context, to, drawn.value),
                      ),
                      null => Reveal(
                        duration: const Duration(milliseconds: 1500),
                        builder: (context, t) => _line(context, to, t),
                      ),
                    },
                  ),
                ),
              ),
              height(to.altitudeM, Alignment.topRight),
            ],
          ),
          const SizedBox(height: 6),
          // Names have the whole width between them, which the heights leave to
          // the climb.
          if (PassTicket.isLarge(context)) ...[
            from,
            top,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: from),
                const SizedBox(width: 12),
                Expanded(child: top),
              ],
            ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, Waypoint to, double t) => CustomPaint(
    size: Size.infinite,
    painter: _ClimbPainter(
      heights: [for (var i = 0; i <= 24; i++) trek.altitudeAt(to.km * i / 24)],
      t: t,
      ink: context.palette.ink,
      flag: context.palette.sun,
    ),
  );
}

class _Height extends StatelessWidget {
  const _Height(this.metres, {required this.feet});

  final int metres;
  final bool feet;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text.rich(
      TextSpan(
        text: Format.count(Format.altitudeValue(metres, feet: feet)),
        style: Type.figure(36, weight: 680).ink(context),
        children: [
          TextSpan(text: feet ? ' ft' : ' m', style: Type.figure(18, weight: 560).soft(context)),
        ],
      ),
      maxLines: 1,
    ),
  );
}

class _ClimbPainter extends CustomPainter {
  const _ClimbPainter({
    required this.heights,
    required this.t,
    required this.ink,
    required this.flag,
  });

  final List<double> heights;
  final double t;
  final Color ink;
  final Color flag;

  @override
  void paint(Canvas canvas, Size size) {
    final low = heights.reduce((a, b) => a < b ? a : b);
    final high = heights.reduce((a, b) => a > b ? a : b);
    final span = high - low < 60 ? 60.0 : high - low;
    const head = 17.0, foot = 4.0;
    Offset at(int i) => Offset(
      4 + i / (heights.length - 1) * (size.width - 14),
      size.height - foot - (heights[i] - low) / span * (size.height - head - foot),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < heights.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final metric = line.computeMetrics().first;
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Dots, like the path on a trek map.
    for (var d = 0.0; d <= metric.length * t; d += 6.2) {
      final spot = metric.getTangentForOffset(d)!.position;
      canvas.drawCircle(spot, 1.25, Paint()..color = ink);
    }
    canvas.drawCircle(at(0), 3.4, Paint()..color = ink);

    final up = clamp01((t - .82) / .18);
    if (up == 0) return;
    final top = at(heights.length - 1);
    final pole = 15.0 * up;
    canvas
      ..drawLine(top, top.translate(0, -pole), pen..strokeWidth = 1.7)
      ..drawPath(
        Path()
          ..moveTo(top.dx, top.dy - pole)
          ..lineTo(top.dx + 10 * up, top.dy - pole + 3.6)
          ..lineTo(top.dx, top.dy - pole + 7.4)
          ..close(),
        Paint()..color = flag,
      );
  }

  @override
  bool shouldRepaint(_ClimbPainter old) =>
      old.t != t || old.ink != ink || !listEquals(old.heights, heights);
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.big = false});

  final String label;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Type.small.soft(context)),
        const SizedBox(height: 2),
        SnugText(
          value,
          lines: null,
          style: big
              ? Type.figure(
                  22,
                  weight: 660,
                  width: 88,
                ).copyWith(color: context.palette.ink, height: 1.2)
              : Type.label.ink(context),
        ),
      ],
    ),
  );
}
