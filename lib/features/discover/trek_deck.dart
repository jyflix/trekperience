import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'trek_status.dart';

/// The colour of a trek's pin. A word always goes with it: see [MapLegend] and
/// the line on each card.
enum PinKind {
  inSeason('In season'),
  outOfSeason('Out of season'),
  shut('Closed or restricted');

  const PinKind(this.label);

  final String label;

  static PinKind of(Trek trek, int month) => switch (trek.access) {
    Access.closed || Access.restricted => shut,
    _ => trek.isInSeason(month) ? inSeason : outOfSeason,
  };

  Color color(Palette c) => switch (this) {
    inSeason => c.sun,
    outOfSeason => const Color(0xFF8FA3B0),
    shut => c.danger,
  };
}

/// How many treks the map shows and what their three caps mean.
class MapLegend extends StatelessWidget {
  const MapLegend({required this.count, super.key});

  final int count;

  static const _scale = 1.2;

  /// Two rows, or three where the words do not fit on one.
  static double heightFor(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _scale).scale(12) / 12;
    return (width < 360 * scale ? 66 : 42) * scale;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _scale,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Format.plural(count, 'trek'), style: Type.smallStrong.ink(context)),
          const SizedBox(height: 5),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final kind in PinKind.values)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(size: const Size(10, 13.4), painter: _CapPainter(kind.color(c), c)),
                    const SizedBox(width: 7),
                    Text(kind.label, style: Type.caption.soft(context)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CapPainter extends CustomPainter {
  const _CapPainter(this.cap, this.c);

  final Color cap;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final stone = const StoneBorder(foot: 1.4).getOuterPath(box);
    canvas
      ..drawPath(
        stone,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.night ? const Color(0xFF0B141B) : const Color(0xFF1B2B36),
      )
      ..drawPath(stone, Paint()..color = const Color(0xFFFDFCF7))
      ..clipPath(stone)
      ..drawRect(Rect.fromLTWH(0, 0, size.width, size.height * .46), Paint()..color = cap);
  }

  @override
  bool shouldRepaint(_CapPainter old) => old.cap != cap || old.c != c;
}

/// The treks on the map as a row of cards, in step with the pins: swiping the
/// row walks from place to place.
class TrekDeck extends ConsumerStatefulWidget {
  const TrekDeck({
    required this.treks,
    required this.selected,
    required this.month,
    required this.onSelect,
    super.key,
  });

  final List<Trek> treks;
  final String selected;
  final int month;
  final ValueChanged<String> onSelect;

  /// Tall enough for a name and two lines under it.
  static double heightFor(BuildContext context) =>
      30 + MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _scale).scale(94);

  static const _scale = 1.3;

  @override
  ConsumerState<TrekDeck> createState() => _TrekDeckState();
}

class _TrekDeckState extends ConsumerState<TrekDeck> {
  late final _pages = PageController(viewportFraction: .9, initialPage: _index);

  /// Set while the row moves by itself, so that it does not report every card
  /// it passes as a choice.
  bool _following = false;

  /// Counts its ways. A second pin, picked at once, cuts the first way short.
  int _way = 0;

  int get _index {
    final at = widget.treks.indexWhere((trek) => trek.id == widget.selected);
    return at < 0 ? 0 : at;
  }

  @override
  void didUpdateWidget(TrekDeck old) {
    super.didUpdateWidget(old);
    final page = _pages.hasClients ? _pages.page?.round() : null;
    if (page == null || page == _index) return;
    final far = (page - _index).abs() > 3 || Motion.reduced(context);
    _following = true;
    final way = ++_way;
    void arrive() {
      if (way == _way) _following = false;
    }

    if (far) {
      // A new row under a new pin; running past a dozen cards says nothing.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pages.jumpToPage(_index);
        arrive();
      });
    } else {
      _pages
          .animateToPage(_index, duration: Motion.settle, curve: Motion.ascend)
          .whenComplete(arrive);
    }
  }

  void _choose(int page) {
    if (_following) return;
    Haptics.tick();
    widget.onSelect(widget.treks[page].id);
  }

  /// A finger can stop the row on its way to a pin. Then the card it comes to rest
  /// on is the one they want.
  bool _onRest(ScrollEndNotification _) {
    final page = _pages.page?.round();
    if (page != null && page != _index) _choose(page);
    return false;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: TrekDeck.heightFor(context),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: TrekDeck._scale,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onRest,
        child: PageView.builder(
          controller: _pages,
          itemCount: widget.treks.length,
          onPageChanged: _choose,
          itemBuilder: (context, i) {
            final trek = widget.treks[i];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: Corners.cardAll,
                  border: Border.all(color: context.palette.line),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
                  child: LayoutBuilder(
                    // On a small phone with large text a long name takes the
                    // room of the lines under it; then the card shrinks a little.
                    builder: (context, box) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: TrekLine(
                          trek: trek,
                          detail: ref.statusOf(trek, widget.month),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: context.palette.inkFaint,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
