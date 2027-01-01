import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/passport_paper.dart';
import '../../common/stamp_art.dart';
import '../../common/stamp_style.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';
import 'recap_scene.dart';
import 'recap_story.dart';

/// The stamp comes down on a page of the passport. A simulated walk leaves only
/// its outline in pencil, and so does a day on the way to the top.
class SealMoment extends ConsumerStatefulWidget {
  const SealMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  @override
  ConsumerState<SealMoment> createState() => _SealMomentState();
}

class _SealMomentState extends ConsumerState<SealMoment> {
  bool _struck = false;

  /// The blow, as a share of the moment.
  static const _strike = .2;

  @override
  void initState() {
    super.initState();
    widget.play.addListener(_listen);
  }

  void _listen() {
    if (_struck || widget.play.value < _strike) return;
    _struck = true;
    if (widget.story.stampedOn != null) Haptics.strike();
  }

  @override
  void dispose() {
    widget.play.removeListener(_listen);
    _art?.dispose();
    super.dispose();
  }

  StampArt? _art;

  /// The same print that the passport keeps.
  StampArt? _stamp() {
    final trek = widget.story.trek, feet = ref.feet;
    if (trek == null) return null;
    if (_art case final art? when art.feet == feet) return art;
    _art?.dispose();
    final story = widget.story;
    return _art = StampArt(trek, story.stampedOn ?? story.log.startedAt, feet: feet);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final story = widget.story;
    final simulated = story.log.simulated;
    final isStamped = story.stampedOn != null;
    final still = Motion.reduced(context);
    final size = MediaQuery.sizeOf(context);
    final isShort = size.height < 700;
    final earned = story.earned.take(3).toList();
    final seal = math.min(size.width * .66, size.height * (earned.isEmpty ? .36 : .3));
    final art = _stamp();
    return ColoredBox(
      color: c.surface,
      child: Column(
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: MomentWords(
              ink: c.ink,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    isStamped
                        ? 'You did it'
                        : simulated
                        ? 'Your stamp goes here'
                        : story.expedition == null
                        ? 'Over before it began'
                        : 'This part is done',
                    style: Type.hero,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isStamped
                      ? 'The stamp of ${story.name} is in your passport.'
                      : simulated
                      ? 'This walk was simulated, so the place stays open until you have been there.'
                      : story.expedition == null
                      ? 'There is nothing in it to count, so your passport stays as it was.'
                      : 'It counts in your passport. The stamp of ${story.name} comes once you have '
                            'walked to ${story.trek?.high.name ?? 'the top'}.',
                  style: Type.heading.vary(weight: 520),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: CustomPaint(
                  painter: const _PagePainter(),
                  child: RepaintBoundary(
                    child: SizedBox(
                      width: math.min(size.width - 48, seal * 1.45),
                      height: seal * 1.28,
                      child: art == null
                          ? null
                          : CustomPaint(
                              painter: _StrikePainter(
                                art,
                                play: still ? kAlwaysCompleteAnimation : widget.play,
                                size: seal,
                                isOutline: !isStamped,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (earned.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, isShort ? 20 : 48),
              child: AnimatedBuilder(
                animation: widget.play,
                builder: (context, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, milestone) in earned.indexed)
                      Flexible(
                        child: _Earned(
                          milestone,
                          t: still ? 1 : stretch(widget.play.value, .34 + i * .08, .48 + i * .08),
                          width: isShort ? 54 : 70,
                        ),
                      ),
                  ],
                ),
              ),
            )
          else
            SizedBox(height: isShort ? 24 : 72),
        ],
      ),
    );
  }
}

/// A loose page of the passport. It is paper, so it stays pale in the dark.
class _PagePainter extends CustomPainter {
  const _PagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final page = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-.025)
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRRect(
        page.shift(const Offset(0, 8)),
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..save()
      ..clipRRect(page);
    paintPaper(canvas, page.outerRect, seed: 5);
    canvas
      ..restore()
      ..drawRRect(
        page,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = BookPaint.edge,
      );
  }

  @override
  bool shouldRepaint(_PagePainter old) => false;
}

/// The stamp comes down on the page: faster and faster, a hair of a rebound,
/// and then the ink dries. Without a stamp there is a pencil line.
class _StrikePainter extends CustomPainter {
  _StrikePainter(this.art, {required this.play, required this.size, required this.isOutline})
    : super(repaint: play);

  final StampArt art;
  final Animation<double> play;
  final double size;
  final bool isOutline;

  @override
  void paint(Canvas canvas, Size page) {
    final t = play.value;
    final fall = isOutline ? 1.0 : clamp01((t - .1) / (_SealMomentState._strike - .1));
    if (fall <= 0) return;
    final after = math.max(0.0, t - _SealMomentState._strike) * 6.4;
    final give = isOutline || t >= 1 ? 0.0 : .035 * math.sin(after * 30) * math.exp(-after * 9);
    final shown = isOutline ? stretch(t, .06, .3, Curves.easeOut) : clamp01(fall * 3);
    canvas
      ..translate(page.width / 2, page.height / 2)
      ..rotate(art.style.tilt)
      ..scale(size / StampStyle.box.width * (lerp(2.5, 1, fall * fall * fall) + give))
      ..translate(-100, -100);
    if (shown < 1) {
      canvas.saveLayer(
        (Offset.zero & StampStyle.box).inflate(12),
        Paint()..color = Colors.black.withValues(alpha: shown),
      );
    }
    if (isOutline) {
      pencilStamp(canvas, art.style);
    } else {
      art.paint(canvas, wet: fall < 1 ? 1 : 1 - clamp01((t - _SealMomentState._strike) * 3));
    }
    if (shown < 1) canvas.restore();
  }

  @override
  bool shouldRepaint(_StrikePainter old) =>
      old.art != art || old.size != size || old.play != play || old.isOutline != isOutline;
}

/// A milestone this walk brought, rising out of the ground.
class _Earned extends StatelessWidget {
  const _Earned(this.milestone, {required this.t, required this.width});

  final Milestone milestone;
  final double t, width;

  /// The same five that mark roles.
  static Color _cap(MilestoneCap cap) => switch (cap) {
    MilestoneCap.orange => Role.explorer,
    MilestoneCap.yellow => Role.member,
    MilestoneCap.green => Role.leader,
    MilestoneCap.blue => Role.organiser,
    MilestoneCap.black => Role.admin,
  }.cap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: clamp01(t),
            child: RoadStone(
              cap: _cap(milestone.cap),
              width: width,
              seed: milestone.id.length,
              child: const Icon(Icons.check_rounded, size: 34, color: StonePaint.ink),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Opacity(
          opacity: clamp01(t),
          child: Text(
            milestone.title,
            maxLines: 2,
            textAlign: TextAlign.center,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
            style: Type.smallStrong.ink(context),
          ),
        ),
      ],
    ),
  );
}
