import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'desk_filter.dart';
import 'desk_leaf.dart';
import 'ticket_paper.dart';

/// One booking as the ticket it is. Tap it and its lower half folds down with
/// the people, the extras and the money. Cancel it and the stub tears off.
class DeskTicket extends StatefulWidget {
  const DeskTicket({
    required this.entry,
    required this.now,
    required this.open,
    required this.onTap,
    this.showTrek = true,
    super.key,
  });

  final DeskEntry entry;
  final DateTime now;
  final bool open;
  final VoidCallback onTap;

  /// False in a list that is about one batch anyway.
  final bool showTrek;

  @override
  State<DeskTicket> createState() => _DeskTicketState();
}

class _DeskTicketState extends State<DeskTicket> with TickerProviderStateMixin {
  late final _fold = AnimationController(
    vsync: this,
    duration: Motion.settle,
    reverseDuration: Motion.base,
    value: widget.open ? 1 : 0,
  );
  late final _folding = CurvedAnimation(
    parent: _fold,
    curve: Motion.ascend,
    reverseCurve: Motion.cross,
  );
  late final _tear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: _isOff ? 1 : 0,
  );
  late final _tearing = CurvedAnimation(parent: _tear, curve: Motion.cross);

  bool get _isOff => widget.entry.booking.isCancelled;

  @override
  void didUpdateWidget(DeskTicket old) {
    super.didUpdateWidget(old);
    final still = Motion.reduced(context);
    if (widget.open != old.open) {
      if (still) {
        _fold.value = widget.open ? 1 : 0;
      } else {
        widget.open ? _fold.forward() : _fold.reverse();
      }
    }
    if (_isOff && !old.entry.booking.isCancelled) {
      Haptics.strike();
      still ? _tear.value = 1 : _tear.forward();
    }
  }

  @override
  void dispose() {
    _folding.dispose();
    _fold.dispose();
    _tearing.dispose();
    _tear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_folding, _tearing]),
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            expanded: widget.open,
            child: Pressable(
              onTap: widget.onTap,
              depth: .012,
              label: _label(),
              focusRadius: const BorderRadius.all(Radius.circular(16)),
              child: _Front(
                entry: widget.entry,
                now: widget.now,
                showTrek: widget.showTrek,
                fold: _folding.value,
                torn: _tearing.value,
              ),
            ),
          ),
        ),
        if (_fold.value > 0)
          FoldedLeaf(
            open: _folding.value.clamp(0, 1),
            child: DeskLeaf(entry: widget.entry, now: widget.now),
          ),
      ],
    ),
  );

  String _label() {
    final booking = widget.entry.booking;
    final (_, words, _) = standingOf(booking);
    return '${booking.leadName}, ${Format.plural(booking.heads, 'seat')} on '
        '${widget.entry.departure.trek.name}, ${widget.entry.departure.dates}. '
        '${Format.inr(_amountOf(booking))}. $words. Code ${booking.code}.';
  }
}

/// What the seats cost that are on it, or for a cancelled one all that was ever
/// paid, which is what [standingOf] holds the refund against.
int _amountOf(Booking booking) => booking.isCancelled ? booking.paidInr : booking.fare.total;

/// How a booking stands, as an icon, in words and in its colour.
(IconData, String, Color Function(Palette)) standingOf(Booking booking) {
  final inNow = booking.people.where((p) => booking.checkedInIds.contains(p.id)).length;
  return switch (booking.status) {
    BookingStatus.cancelled => (
      Icons.close_rounded,
      // With what came back for seats given up before, as on the pass.
      switch (booking.returnedInr) {
        0 => 'Cancelled, nothing back',
        final back when back == booking.paidInr => 'Cancelled, all of it back',
        final back => 'Cancelled, ${Format.inr(back)} back',
      },
      (c) => c.danger,
    ),
    BookingStatus.checkedIn => (Icons.how_to_reg_rounded, 'Checked in', (c) => c.good),
    BookingStatus.confirmed when inNow > 0 => (
      Icons.how_to_reg_outlined,
      '$inNow of ${booking.heads} checked in',
      (c) => c.warn,
    ),
    BookingStatus.confirmed => (Icons.check_rounded, 'Confirmed', (c) => c.inkSoft),
    BookingStatus.completed => (Icons.flag_rounded, 'Completed', (c) => c.inkSoft),
  };
}

class _Front extends StatelessWidget {
  const _Front({
    required this.entry,
    required this.now,
    required this.showTrek,
    required this.fold,
    required this.torn,
  });

  final DeskEntry entry;
  final DateTime now;
  final bool showTrek;
  final double fold, torn;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final booking = entry.booking;
    final (icon, words, tint) = standingOf(booking);
    final color = tint(c);
    final isIn = booking.status == BookingStatus.checkedIn;
    final off = booking.isCancelled;
    final others = booking.heads - 1;
    return CustomPaint(
      painter: TicketPaper(
        c: c,
        torn: torn,
        open: fold.clamp(0, 1),
        seed: booking.code.hashCode,
        stubColor: isIn ? c.goodWash : Color.lerp(c.surface, c.sunken, off ? torn : 0)!,
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 15, 14, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: booking.leadName,
                      children: [
                        if (others > 0)
                          TextSpan(text: '  and $others more', style: Type.small.soft(context)),
                      ],
                    ),
                    style: Type.bodyStrong.copyWith(color: off ? c.inkSoft : c.ink, height: 1.25),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    showTrek
                        ? '${entry.departure.trek.name}, ${entry.departure.dates}'
                        : 'Booked ${Format.ago(booking.createdAt, now)}',
                    style: Type.small.soft(context),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Icon(icon, size: 16, color: color),
                      const SizedBox(width: 5),
                      Flexible(child: Text(words, style: Type.smallStrong.tint(color))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: TicketPaper.stub,
            child: Transform(
              transform: TicketPaper.drift(torn, const Size(TicketPaper.stub, 60)),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.25,
                child: Opacity(
                  opacity: 1 - .45 * torn,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${booking.heads}', style: Type.figure(30).ink(context)),
                      Text(
                        booking.heads == 1 ? 'seat' : 'seats',
                        style: Type.caption.soft(context),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        Format.inr(_amountOf(booking)),
                        style: Type.figure(15, weight: 580).copyWith(
                          color: c.inkSoft,
                          decoration: off ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
