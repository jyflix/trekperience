import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/studio_draft.dart';
import 'studio_parts.dart';

/// The year as twelve windows. A tap lights one, a second shuts it, a third
/// leaves it open to question.
class MonthsStep extends StatelessWidget {
  const MonthsStep({required this.draft, required this.change, super.key});

  final StudioDraft draft;
  final Change change;

  void _tap(int month) {
    Haptics.tick();
    change((d) {
      if (d.best.contains(month)) {
        return d.copyWith(best: d.best.difference({month}), avoid: {...d.avoid, month});
      }
      if (d.avoid.contains(month)) return d.copyWith(avoid: d.avoid.difference({month}));
      return d.copyWith(best: {...d.best, month});
    });
  }

  @override
  Widget build(BuildContext context) {
    final best = [...draft.best]..sort(), avoid = [...draft.avoid]..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          'Tap a month once if it is good, twice if people should stay away.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 18),
        for (var row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _Month(
                      month: row * 4 + i + 1,
                      good: draft.best.contains(row * 4 + i + 1),
                      shut: draft.avoid.contains(row * 4 + i + 1),
                      onTap: () => _tap(row * 4 + i + 1),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 10),
        Text(
          [
            best.isEmpty ? 'No month is marked as good yet.' : 'Good: ${Format.monthList(best)}.',
            if (avoid.isNotEmpty) 'Stay away: ${Format.monthList(avoid)}.',
          ].join(' '),
          style: Type.smallStrong.ink(context),
        ),
        Ask(
          'How cold do the nights get?',
          why: 'At the highest camp, in the coldest of the good months.',
          top: 30,
          child: Row(
            children: [
              RoundAction(
                icon: Icons.remove_rounded,
                label: 'One degree colder',
                onPressed: draft.nightTempC <= -35
                    ? null
                    : () => change((d) => d.copyWith(nightTempC: d.nightTempC - 1)),
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    Format.celsius(draft.nightTempC),
                    textAlign: TextAlign.center,
                    style: Type.figure(34).ink(context),
                  ),
                ),
              ),
              RoundAction(
                icon: Icons.add_rounded,
                label: 'One degree warmer',
                onPressed: draft.nightTempC >= 30
                    ? null
                    : () => change((d) => d.copyWith(nightTempC: d.nightTempC + 1)),
              ),
            ],
          ),
        ),
        ExcludeSemantics(
          child: Slider(
            value: draft.nightTempC.toDouble(),
            min: -35,
            max: 30,
            divisions: 65,
            onChanged: (v) => change((d) => d.copyWith(nightTempC: v.round())),
          ),
        ),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.month, required this.good, required this.shut, required this.onTap});

  final int month;
  final bool good, shut;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final word = good
        ? 'Good'
        : shut
        ? 'Avoid'
        : '';
    return Pressable(
      onTap: onTap,
      depth: .05,
      label:
          '${Format.month(month)}, ${good
              ? 'good'
              : shut
              ? 'stay away'
              : 'not marked'}',
      // A second tap says something else than the first, on the same month.
      name: Format.month(month),
      child: TweenAnimationBuilder<double>(
        // The light comes up from the sill, and the shutter comes down.
        tween: Tween(end: good ? 1 : (shut ? -1 : 0)),
        duration: Motion.reduced(context) ? Duration.zero : Motion.base,
        curve: Motion.ascend,
        builder: (context, t, child) => CustomPaint(painter: _WindowPainter(t, c), child: child),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  Format.monthShort(month),
                  style: Type.bodyStrong.copyWith(color: good ? c.onSun : c.ink, height: 1.2),
                ),
                Text(word, style: Type.caption.copyWith(color: good ? c.onSun : c.inkSoft)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WindowPainter extends CustomPainter {
  _WindowPainter(this.t, this.c);

  /// 1 lit, 0 open, -1 shut.
  final double t;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14));
    canvas
      ..save()
      ..clipRRect(frame)
      ..drawColor(c.surface, BlendMode.src);
    final light = clamp01(t), shade = clamp01(-t);
    if (light > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, size.height * (1 - light), size.width, size.height * light),
        Paint()..color = c.sun,
      );
    }
    if (shade > 0) {
      canvas
        ..clipRect(Rect.fromLTWH(0, 0, size.width, size.height * shade))
        ..drawColor(c.sunken, BlendMode.src);
      final slat = Paint()
        ..color = c.inkFaint.withValues(alpha: .38)
        ..strokeWidth = 1;
      for (var x = -size.height; x < size.width; x += 7) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), slat);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.t != t || old.c != c;
}
