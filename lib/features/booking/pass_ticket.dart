import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../data/store/bookings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'ticket_back.dart';
import 'ticket_front.dart';
import 'ticket_stamp.dart';
import 'ticket_turn.dart';

/// The mark a pass carries: nothing at first, then who is in, or that it was
/// cancelled.
@immutable
class PassMark {
  const PassMark._(this.title, this.detail, this.weight, {this.cancelled = false});

  /// Null while nobody has been checked in.
  static PassMark? of(Booking booking, {String? leader}) {
    if (booking.isCancelled) {
      return const PassMark._('Cancelled', 'not valid', 1000, cancelled: true);
    }
    final heads = booking.heads;
    final inside = booking.people.where((p) => booking.checkedInIds.contains(p.id)).length;
    if (inside == 0) return null;
    return PassMark._(
      inside == heads ? 'Checked in' : '$inside of $heads in',
      leader == null ? 'by the leader' : 'by $leader',
      inside,
    );
  }

  final String title;
  final String detail;

  /// Grows with every mark. Only a heavier one is stamped on with a blow; when
  /// a leader takes a tick back, the mark just changes.
  final int weight;
  final bool cancelled;
}

/// How heavy the mark was when each pass was last looked at. A leader may check
/// people in while the pass is closed, or while someone else has this phone;
/// then the stamp comes down the next time it is opened.
final seenMarksProvider = NotifierProvider<SeenMarks, Map<String, int>>(SeenMarks.new);

class SeenMarks extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void saw(String bookingId, int weight) => state = {...state, bookingId: weight};
}

/// A boarding pass that can be turned over and gets stamped as you watch.
class PassTicket extends ConsumerStatefulWidget {
  const PassTicket({
    required this.trip,
    required this.showBack,
    required this.onTurned,
    required this.sceneHeight,
    super.key,
  });

  final Trip trip;
  final bool showBack;
  final ValueChanged<bool> onTurned;
  final double sceneHeight;

  /// The stub at normal text size.
  static const stub = 122.0;

  /// Letters grow as anywhere else, and the ticket in height with them, up to
  /// where the code no longer fits across.
  static TextScaler scalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);

  /// Whether letters are so large that what stands side by side on a ticket has
  /// to go below each other.
  static bool isLarge(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;

  @override
  ConsumerState<PassTicket> createState() => _PassTicketState();
}

class _PassTicketState extends ConsumerState<PassTicket> with SingleTickerProviderStateMixin {
  late final _landing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..addListener(_strike);

  /// The rest of the landing, from the strike on.
  late final _blow = CurvedAnimation(
    parent: _landing,
    curve: const Interval(TicketStamp.strikeAt, 1),
  );

  PassMark? _mark;
  bool _struck = false;
  Timer? _wait;

  Booking get _booking => widget.trip.booking;

  PassMark? _markNow() {
    final leaderId = widget.trip.batch.leaderId;
    final leader = leaderId == null ? null : ref.read(userByIdProvider(leaderId));
    return PassMark.of(_booking, leader: leader?.firstName);
  }

  @override
  void initState() {
    super.initState();
    final mark = _markNow();
    if (mark == null) return;
    final seen = ref.read(seenMarksProvider)[_booking.id];
    final old = _booking.status == BookingStatus.completed || mark.cancelled;
    if (seen == null ? old : seen >= mark.weight) {
      _mark = mark;
      _landing.value = 1;
    } else {
      _wait = Timer(const Duration(milliseconds: 1100), () => _land(mark));
    }
  }

  @override
  void didUpdateWidget(PassTicket old) {
    super.didUpdateWidget(old);
    final mark = _markNow();
    if (mark?.weight == _mark?.weight) {
      // "1 of 3 in" becomes "1 of 2 in" when somebody gives up a seat.
      _mark = mark;
      return;
    }
    _wait?.cancel();
    if (mark == null || mark.weight < (_mark?.weight ?? 0)) {
      _mark = mark;
      _landing.value = mark == null ? 0 : 1;
      return;
    }
    if (!widget.showBack) {
      _wait = Timer(const Duration(milliseconds: 260), () => _land(mark));
      return;
    }
    // The leader has just scanned the back. Let the ticks there be seen, turn
    // the pass over, and then stamp it.
    _wait = Timer(const Duration(milliseconds: 750), () {
      if (!mounted) return;
      widget.onTurned(false);
      _wait = Timer(const Duration(milliseconds: 720), () => _land(mark));
    });
  }

  void _land(PassMark mark) {
    if (!mounted) return;
    setState(() => _mark = mark);
    _struck = false;
    if (Motion.reduced(context)) {
      _landing.value = 1;
      _strike();
    } else {
      _landing.forward(from: 0);
    }
  }

  void _strike() {
    if (_struck || _landing.value < TicketStamp.strikeAt) return;
    _struck = true;
    Haptics.strike();
    if (_mark case final mark?) {
      // Not while the frame is being built.
      scheduleMicrotask(() {
        if (mounted) ref.read(seenMarksProvider.notifier).saw(_booking.id, mark.weight);
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _blow.dispose();
    _landing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = PassTicket.scalerOf(context);
    final stub = scaler.scale(PassTicket.stub);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: TicketTurn(
        stub: stub,
        showBack: widget.showBack,
        onTurned: widget.onTurned,
        blow: _blow,
        front: (context, light) => Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            TicketFront(
              trip: widget.trip,
              light: light,
              stub: stub,
              sceneHeight: widget.sceneHeight,
            ),
            Positioned(
              right: 14,
              bottom: (stub - TicketStamp.heightFor(StampPlace.width)) / 2 - 4,
              child: _stampHere(context),
            ),
          ],
        ),
        back: (context, light) => TicketBack(trip: widget.trip, light: light, stub: stub),
      ),
    );
  }

  Widget _stampHere(BuildContext context) {
    final c = context.palette;
    return AnimatedBuilder(
      animation: _landing,
      builder: (context, _) {
        final mark = _mark;
        final t = _landing.value;
        return SizedBox(
          width: StampPlace.width,
          height: TicketStamp.heightFor(StampPlace.width),
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              StampPlace(shown: mark == null ? 1 : 1 - clamp01(t / TicketStamp.strikeAt)),
              if (mark != null)
                OverflowBox(
                  maxWidth: 200,
                  maxHeight: 220,
                  child: TicketStamp(
                    title: mark.title,
                    detail: mark.detail,
                    icon: mark.cancelled ? Icons.close_rounded : Icons.check_rounded,
                    ink: mark.cancelled ? c.danger : c.good,
                    t: t,
                    width: 92,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The empty place on the stub where the leader's stamp will go.
class StampPlace extends StatelessWidget {
  const StampPlace({this.shown = 1, super.key});

  final double shown;

  static const width = 78.0;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: shown,
    child: SizedBox(
      width: width,
      height: TicketStamp.heightFor(width),
      child: CustomPaint(
        painter: _DashedStone(context.palette.inkFaint),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
          child: Center(
            child: Text(
              'Stamped\nat check-in',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: Type.caption.faint(context),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DashedStone extends CustomPainter {
  const _DashedStone(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = const StoneBorder(foot: 9).getOuterPath((Offset.zero & size).deflate(1));
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7.5) {
        canvas.drawPath(metric.extractPath(d, d + 4), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedStone old) => old.color != color;
}
