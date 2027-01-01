import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/settings.dart';
import 'climb_line.dart';
import 'recap_scene.dart';
import 'recap_story.dart';

/// The last moment: the walk on one card, to send or to keep.
class CardMoment extends ConsumerStatefulWidget {
  const CardMoment({required this.story, required this.onAgain, required this.gestures, super.key});

  final RecapStory story;
  final VoidCallback onAgain;

  /// What the page listens to wherever there is no button.
  final Widget gestures;

  @override
  ConsumerState<CardMoment> createState() => _CardMomentState();
}

class _CardMomentState extends ConsumerState<CardMoment> {
  final _picture = GlobalKey();

  Future<void> _share() {
    final story = widget.story, log = story.log;
    final walked =
        '${Format.km(log.distanceKm)} on foot, ${Format.altitude(log.maxAltitudeM, feet: ref.read(settingsProvider).feet)} at the highest.';
    return Outside.sharePicture(
      context,
      _picture,
      name: 'trekperience-${log.trekId}',
      text: log.simulated ? '${story.name}, a simulated walk. $walked' : '${story.name}. $walked',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: c.ground),
        widget.gestures,
        Column(
          children: [
            SizedBox(height: recapTop(context) - 6),
            Expanded(
              child: Padding(
                padding: Space.pageOf(context),
                child: IgnorePointer(
                  child: Center(
                    child: FittedBox(
                      child: Ascend(
                        rise: 60,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: Corners.cardAll,
                            boxShadow: [
                              if (!c.night)
                                const BoxShadow(
                                  color: Color(0x2E071219),
                                  blurRadius: 22,
                                  offset: Offset(0, 9),
                                ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: Corners.cardAll,
                            child: RepaintBoundary(
                              key: _picture,
                              child: WalkCard(story: widget.story),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: Space.pageOf(context),
              child: Row(
                children: [
                  Expanded(
                    child: QuietButton(
                      label: 'In the journal',
                      expand: true,
                      onPressed: () => context.push(Routes.journalEntry(widget.story.log.id)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  RoundAction(
                    icon: Icons.replay_rounded,
                    label: 'Tell it again',
                    onPressed: widget.onAgain,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            BottomDock(
              child: SunButton(
                label: 'Share this picture',
                icon: Icons.ios_share_rounded,
                onPressed: _share,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The walk as a picture. Always the same size and the same light, whatever
/// phone it is made on.
class WalkCard extends ConsumerWidget {
  const WalkCard({required this.story, super.key});

  final RecapStory story;

  static const size = Size(320, 400);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = story.log;
    final ink = SceneMoment.inkAt(story, story.startHour);
    final trek = story.trek;
    final scene = trek?.scene ?? EmptyState.quiet;
    const dark = Color(0xFF0E1D26);
    return MediaQuery.withNoTextScaling(
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Diorama(scene: scene, hour: story.startHour, alive: false),
            CustomPaint(painter: _CardPainter(story.climb)),
            Positioned(
              left: 20,
              right: 20,
              top: 18,
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: ink,
                  shadows: ink == Colors.white
                      ? const [Shadow(color: Color(0x66071219), blurRadius: 12)]
                      : null,
                ),
                child: CustomPaint(
                  painter: QuietSky(Light.at(story.startHour, scene.air).skyTop, ink, fade: 60),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        log.simulated
                            ? 'Simulated walk, ${Format.date(log.startedAt)}'
                            : Format.date(log.startedAt),
                        style: Type.smallStrong,
                      ),
                      Text(
                        story.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.display,
                      ),
                      if (trek != null) Text(trek.devanagari, style: Type.hindi(16)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      for (final (value, name) in [
                        (Format.km(log.distanceKm), 'on foot'),
                        (ref.altitude(log.ascentM), 'climbed'),
                        (ref.altitude(log.maxAltitudeM), 'highest'),
                      ])
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(value, style: Type.figure(23, weight: 700).tint(dark)),
                              Text(name, style: Type.caption.tint(const Color(0xFF485B67))),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Trekperience', style: Type.smallStrong.tint(dark)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Snow in front of the scene, with the climb for its edge.
class _CardPainter extends CustomPainter {
  _CardPainter(this.climb);

  final ClimbLine climb;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = climb.framed(size.width, size.height * .52, size.height * .7);
    final ridge = climb.skyline(frame, size.width);
    final top = climb.top(frame);
    canvas
      ..drawPath(
        Path.from(ridge)
          ..lineTo(size.width + 2, size.height)
          ..lineTo(-2, size.height)
          ..close(),
        Paint()..color = const Color(0xFFF8FAFB),
      )
      ..drawPath(
        climb.path(frame),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFFFFC426),
      )
      ..drawCircle(top, 5.5, Paint()..color = const Color(0xFF0E1D26))
      ..drawCircle(top, 2.6, Paint()..color = const Color(0xFFFFC426));
  }

  @override
  bool shouldRepaint(_CardPainter old) => old.climb != climb;
}
