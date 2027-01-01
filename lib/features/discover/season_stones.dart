import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/controls.dart' show Tone;
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'stone_badge.dart';
import 'trek_status.dart';

/// The treks of a month in a row. As the year turns, those whose time is over
/// sink into the ground and those whose time comes rise out of it; the rest
/// stay where they are.
class SeasonStones extends ConsumerStatefulWidget {
  const SeasonStones({required this.treks, required this.turn, super.key});

  /// Every trek, in the order they stand.
  final List<Trek> treks;

  /// In months from January.
  final Animation<double> turn;

  static const double width = 158, height = 237, gap = 14;

  @override
  ConsumerState<SeasonStones> createState() => _SeasonStonesState();
}

class _SeasonStonesState extends ConsumerState<SeasonStones> {
  final _scroll = ScrollController();
  late int _from = widget.turn.value.floor();
  late int _nearest = widget.turn.value.round();

  @override
  void initState() {
    super.initState();
    widget.turn.addListener(_turned);
  }

  void _turned() {
    final from = widget.turn.value.floor(), nearest = widget.turn.value.round();
    if (from == _from && nearest == _nearest) return;
    // A new month starts at its first stone.
    if (nearest != _nearest && _scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
    setState(() {
      _from = from;
      _nearest = nearest;
    });
  }

  @override
  void dispose() {
    widget.turn.removeListener(_turned);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final before = _from % 12 + 1, after = (_from + 1) % 12 + 1;
    final shown = [
      for (final trek in widget.treks)
        if (trek.isInSeason(before) || trek.isInSeason(after)) trek,
    ];
    final month = _nearest % 12 + 1;
    return SizedBox(
      height: SeasonStones.height + 10,
      child: CustomPaint(
        foregroundPainter: _GroundPainter(context.palette),
        child: ListView.builder(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(
            left: Space.gutter,
            right: Space.gutter - SeasonStones.gap,
          ),
          itemCount: shown.length,
          findChildIndexCallback: (key) {
            final at = shown.indexWhere((trek) => trek.id == (key as ValueKey<String>).value);
            return at < 0 ? null : at;
          },
          itemBuilder: (context, i) {
            final trek = shown[i];
            return _Rising(
              key: ValueKey(trek.id),
              turn: widget.turn,
              from: _from,
              before: trek.isInSeason(before),
              after: trek.isInSeason(after),
              child: _stone(trek, month),
            );
          },
        ),
      ),
    );
  }

  Widget _stone(Trek trek, int month) {
    final note = monthNote(trek, month, ref.watch(openDatesProvider(trek.id)));
    // A carved stone has one size; its page repeats everything in large type.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Shouldered(
        badge: StoneHeart(trek),
        child: TrekStone(
          trek: trek,
          width: SeasonStones.width,
          height: SeasonStones.height,
          alive: false,
          note: note?.text,
          noteTone: note?.tone ?? Tone.plain,
          canSave: false,
        ),
      ),
    );
  }
}

/// What to add to a trek under the heading of a month: whether it can be
/// walked at all, or a date in that month.
TrekNote? monthNote(Trek trek, int month, List<OpenDate> dates) {
  if (shutNote(trek) case final shut?) return shut;
  final date = dates.where((date) => date.batch.start.month == month).firstOrNull;
  if (date == null) return null;
  final day = shortDay(date.batch.start);
  return date.seats <= fewSeats
      ? (text: '${Format.plural(date.seats, 'seat')}, $day', tone: Tone.warn)
      : (text: 'From $day', tone: Tone.sun);
}

class _Rising extends StatelessWidget {
  const _Rising({
    required this.turn,
    required this.from,
    required this.before,
    required this.after,
    required this.child,
    super.key,
  });

  final Animation<double> turn;
  final int from;
  final bool before, after;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: turn,
    child: child,
    builder: (context, child) {
      // Still for the first and last bit of the way, so a month looks settled
      // while the thumb rests on it.
      final way = ((turn.value - from - .15) / .7).clamp(0.0, 1.0);
      final eased = way * way * (3 - 2 * way);
      final up = before && after
          ? 1.0
          : before
          ? 1 - eased
          : eased;
      return Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: (SeasonStones.width + SeasonStones.gap) * up,
          height: SeasonStones.height,
          child: up == 0
              ? null
              : ClipRect(
                  clipper: const _AboveGround(),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: SeasonStones.width,
                    maxWidth: SeasonStones.width,
                    child: Transform.translate(
                      offset: Offset(0, (1 - up) * SeasonStones.height),
                      child: child,
                    ),
                  ),
                ),
        ),
      );
    },
  );
}

/// Cuts at the ground only; neighbours may overlap while they make room.
class _AboveGround extends CustomClipper<Rect> {
  const _AboveGround();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-20, -20, math.max(size.width, SeasonStones.width) + 20, size.height);

  @override
  bool shouldReclip(_AboveGround old) => false;
}

/// The ground the stones come out of.
class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.c);

  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    const y = SeasonStones.height;
    final path = Path()..moveTo(0, y + 2);
    for (var x = 0.0; x < size.width + 8; x += 8) {
      path.lineTo(x, y + 2 + math.sin(x * .021) * 1.5);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = c.inkFaint,
    );
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.c != c;
}
