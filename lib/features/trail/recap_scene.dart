import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/weather/sun_times.dart';
import 'recap_story.dart';

/// Where the words of every moment begin, below the bars and the way out.
double recapTop(BuildContext context) => MediaQuery.paddingOf(context).top + 76;

/// A stretch of a moment as a curve of its own: 0 before [from], 1 after [to].
double stretch(double t, double from, double to, [Curve curve = Motion.ascend]) =>
    curve.transform(clamp01((t - from) / (to - from)));

/// Words that come up one after the other, and stay large on any phone.
class MomentWords extends StatelessWidget {
  const MomentWords({required this.ink, required this.children, this.hasShadow = false, super.key});

  final Color ink;
  final List<Widget> children;

  /// Over a scene.
  final bool hasShadow;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context).copyWith(top: recapTop(context)),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Semantics(
        liveRegion: true,
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: ink,
            shadows: hasShadow && ink == Colors.white
                ? const [Shadow(color: Color(0x66071219), blurRadius: 14)]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: Ascend.all(children, from: 2),
          ),
        ),
      ),
    ),
  );
}

/// A moment inside the trek's own country, with the light going on while it is
/// watched.
class SceneMoment extends StatelessWidget {
  const SceneMoment({
    required this.story,
    required this.play,
    required this.hour,
    required this.passes,
    required this.trekker,
    required this.words,
    this.lower = .2,
    super.key,
  });

  final RecapStory story;
  final Animation<double> play;
  final double hour;

  /// Hours that go by meanwhile.
  final double passes;

  /// Where the walkers are, from and to.
  final (double, double) trekker;
  final List<Widget> Function(Color ink) words;

  /// How much more sky there is than a scene usually has, as a share of the
  /// page, so that the summit stands below the last line.
  final double lower;

  /// Ink that can be read on the sky of [story]'s trek at [hour].
  static Color inkAt(RecapStory story, double hour) =>
      Light.at(hour, (story.trek?.scene ?? EmptyState.quiet).air).wantsWhiteText
      ? Colors.white
      : const Color(0xFF0E1D26);

  @override
  Widget build(BuildContext context) {
    final still = Motion.reduced(context);
    final scene = story.trek?.scene ?? EmptyState.quiet;
    final ink = inkAt(story, hour);
    final sky = Light.at(hour, scene.air).skyTop;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: play,
          builder: (context, _) {
            final t = still ? 1.0 : play.value;
            final now = (hour + passes * t) % 24;
            return ColoredBox(
              // The sky goes on above the scene.
              color: Light.at(now, scene.air).skyTop,
              child: FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                heightFactor: 1 - lower,
                child: Transform.scale(
                  // A slow step closer.
                  scale: lerp(1.06, 1, t),
                  child: Diorama(
                    scene: scene,
                    hour: now,
                    alive: !still,
                    trekker: lerp(trekker.$1, trekker.$2, t),
                    moonPhase: moonPhaseAt(story.log.startedAt),
                  ),
                ),
              ),
            );
          },
        ),
        Align(
          alignment: Alignment.topLeft,
          child: CustomPaint(
            painter: QuietSky(sky, ink),
            child: MomentWords(ink: ink, hasShadow: true, children: words(ink)),
          ),
        ),
      ],
    );
  }
}

/// The sky behind the words, in its own colour but deeper, or paler under dark
/// ink. Without it a cloud passing behind a line takes half its letters along.
class QuietSky extends CustomPainter {
  /// For words in [ink] on a sky that is [sky] at the top.
  QuietSky(Color sky, Color ink, {this.fade = 130})
    : color = Color.lerp(sky, ink == Colors.white ? const Color(0xFF071C2E) : Colors.white, .5)!;

  final Color color;

  /// What it takes to fade out again below the last line.
  final double fade;

  @override
  void paint(Canvas canvas, Size size) {
    // The words are as wide as they need to be; the sky is not.
    final sky = Rect.fromLTRB(-200, -40, 3000, size.height + fade);
    final words = (size.height + 40) / sky.height;
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, words, lerp(words, 1, .5), 1],
          colors: [
            for (final share in const [.6, .56, .24, 0.0]) color.withValues(alpha: share),
          ],
        ).createShader(sky),
    );
  }

  @override
  bool shouldRepaint(QuietSky old) => old.color != color || old.fade != fade;
}

/// Setting out.
class StartMoment extends ConsumerWidget {
  const StartMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = story.log;
    return SceneMoment(
      story: story,
      play: play,
      hour: story.startHour,
      passes: .7,
      trekker: (.04, .3),
      words: (ink) => [
        Text(
          log.simulated
              ? 'A simulated walk, ${Format.date(log.startedAt)}'
              : '${Format.day(log.startedAt)} ${log.startedAt.year}',
          style: Type.bodyStrong,
        ),
        const SizedBox(height: 4),
        Semantics(header: true, child: SnugText(story.name, style: Type.hero.tint(ink), lines: 3)),
        if (story.trek case final trek?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(trek.devanagari, style: Type.hindi(21).tint(ink)),
          ),
        // A walk on the sofa began when somebody tapped a button, which is not
        // the hour it shows.
        if (!log.simulated) ...[
          const SizedBox(height: 14),
          Text(
            'You set out ${story.startPlace == null ? '' : 'from ${story.startPlace} '}at '
            '${Format.time(log.startedAt)}.',
            style: Type.title.vary(weight: 560),
          ),
        ],
      ],
    );
  }
}

/// What they saw, each name ticked as it comes.
class SpottedMoment extends StatelessWidget {
  const SpottedMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  @override
  Widget build(BuildContext context) {
    final all = story.log.spotted.toList();
    final room = MediaQuery.sizeOf(context).height < 700 ? 3 : 5;
    final shown = all.length <= room + 1 ? all : all.take(room).toList();
    final rest = all.length - shown.length;
    return SceneMoment(
      story: story,
      play: play,
      // Early, when animals are about.
      hour: 7.2,
      passes: .5,
      trekker: (.4, .5),
      lower: .28,
      words: (ink) => [
        Text(
          story.log.simulated ? 'Ticked off on the way' : 'And on the way you saw',
          style: Type.title,
        ),
        const SizedBox(height: 10),
        for (final (i, name) in shown.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: CustomPaint(
                    size: const Size(25, 22),
                    painter: _TickPainter(play, .1 + i * .09, Motion.reduced(context)),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(child: Text(name, style: Type.display.copyWith(fontSize: 25))),
              ],
            ),
          ),
        if (rest > 0) Text('and $rest more', style: Type.title),
      ],
    );
  }
}

/// A tick made with one stroke of a brush.
class _TickPainter extends CustomPainter {
  _TickPainter(this.play, this.from, this.still) : super(repaint: play);

  final Animation<double> play;
  final double from;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final t = still ? 1.0 : stretch(play.value, from, from + .1, Curves.easeInOut);
    if (t <= 0) return;
    final line =
        (Path()
              ..moveTo(2, size.height * .55)
              ..lineTo(size.width * .36, size.height - 3)
              ..lineTo(size.width - 2, 3))
            .computeMetrics()
            .first;
    canvas.drawPath(
      line.extractPath(0, line.length * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 5
        ..color = const Color(0xFFFFC426),
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.still != still || old.from != from;
}

/// They turned round. Told as what it is, a good decision.
class TurnedMoment extends ConsumerWidget {
  const TurnedMoment({required this.story, required this.play, super.key});

  final RecapStory story;
  final Animation<double> play;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = story.log;
    final end = story.startHour + log.duration.inMinutes / 60;
    return SceneMoment(
      story: story,
      play: play,
      hour: (end < 17 ? 17.1 : 18.0),
      passes: .5,
      trekker: (.55, .22),
      words: (_) => [
        Semantics(header: true, child: Text('And then you turned round', style: Type.hero)),
        const SizedBox(height: 12),
        Text(
          'A good decision. The mountain stays where it is.',
          style: Type.title.vary(weight: 560),
        ),
        const SizedBox(height: 12),
        Text(
          log.simulated
              ? 'This one was simulated, so it leaves nothing in your passport.'
              : story.expedition == null
              ? 'It ended before the first steps, so there is nothing in it to count.'
              : 'All ${Format.km(log.distanceKm)} count in your passport, and so does every metre.',
          style: Type.bodyStrong,
        ),
      ],
    );
  }
}
