import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import 'catalogue_entries.dart';

/// The organiser's treks side by side, just as members meet them. The one in
/// the middle is the one the page below talks about. Past the last stands a
/// stone that is still to be cut.
class CatalogueRail extends StatelessWidget {
  const CatalogueRail({
    required this.entries,
    required this.pages,
    required this.at,
    required this.draftName,
    required this.onPage,
    required this.onNew,
    super.key,
  });

  final List<CatalogueEntry> entries;
  final PageController pages;
  final int at;

  /// Null when nothing is being written.
  final String? draftName;
  final ValueChanged<int> onPage;
  final VoidCallback onNew;

  /// How much of the width one stone takes, for the page's controller.
  static const fraction = .56;

  void _to(BuildContext context, int page) => Motion.reduced(context)
      ? pages.jumpToPage(page)
      : pages.animateToPage(page, duration: Motion.settle, curve: Motion.ascend);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth * fraction - 14, 236.0);
      // The stone's lettering grows with the phone's, so it needs more height.
      final letters = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2).scale(1);
      final height = width * 1.5 * (letters > 1.1 ? 1.1 : 1);
      return SizedBox(
        height: height + 16,
        child: PageView.builder(
          controller: pages,
          clipBehavior: Clip.none,
          onPageChanged: (page) {
            Haptics.tick();
            onPage(page);
          },
          itemCount: entries.length + 1,
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: pages,
            builder: (context, child) {
              final page = pages.hasClients && pages.position.haveDimensions
                  ? pages.page ?? at.toDouble()
                  : at.toDouble();
              final off = (i - page).clamp(-1.0, 1.0);
              // Stones on a slope: the sides stand lower and further back.
              return Transform.translate(
                offset: Offset(-off * 6, off.abs() * 16),
                child: Transform.scale(scale: 1 - off.abs() * .13, child: child),
              );
            },
            child: Align(
              alignment: Alignment.topCenter,
              child: i == entries.length
                  ? _Uncut(
                      width: width,
                      height: height,
                      draftName: draftName,
                      onTap: i == at ? onNew : () => _to(context, i),
                    )
                  : TrekStone(
                      key: ValueKey(entries[i].trek.id),
                      trek: entries[i].trek,
                      width: width,
                      height: height,
                      alive: i == at,
                      canSave: false,
                      note: _note(entries[i].state)?.$1,
                      noteTone: _note(entries[i].state)?.$2 ?? Tone.plain,
                      onTap: i == at ? null : () => _to(context, i),
                    ),
            ),
          ),
        ),
      );
    },
  );

  static (String, Tone)? _note(CatalogueState state) => switch (state) {
    CatalogueState.sentBack => ('Sent back', Tone.danger),
    CatalogueState.inReview => ('In review', Tone.info),
    CatalogueState.paused => ('Paused', Tone.warn),
    _ => null,
  };
}

/// A stone in outline, waiting for its trek.
class _Uncut extends StatelessWidget {
  const _Uncut({
    required this.width,
    required this.height,
    required this.draftName,
    required this.onTap,
  });

  final double width, height;
  final String? draftName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final name = draftName;
    return SizedBox(
      width: width,
      height: height,
      child: Pressable(
        onTap: onTap,
        depth: .025,
        label: name == null ? 'List a new trek' : 'Go on with $name',
        child: CustomPaint(
          painter: _Outline(c),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 30, 16, 16),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    name == null ? Icons.add_rounded : Icons.edit_outlined,
                    size: 34,
                    color: c.ink,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name == null ? 'List a new trek' : 'Go on with $name',
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Type.heading.ink(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Outline extends CustomPainter {
  const _Outline(this.c);

  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final stone = const StoneBorder(foot: 18).getOuterPath((Offset.zero & size).deflate(1));
    canvas.drawPath(stone, Paint()..color = c.surface.withValues(alpha: .5));
    final chalk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = c.inkFaint;
    for (final metric in stone.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 13) {
        canvas.drawPath(metric.extractPath(at, at + 6), chalk);
      }
    }
  }

  @override
  bool shouldRepaint(_Outline old) => old.c != c;
}
