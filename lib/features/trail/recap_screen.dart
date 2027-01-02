import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/journal.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import 'recap_card.dart';
import 'recap_climb.dart';
import 'recap_heights.dart';
import 'recap_scene.dart';
import 'recap_seal.dart';
import 'recap_story.dart';

/// A walk told as a short story. It goes on by itself; a tap goes faster, a
/// finger held down stops it, and a pull downwards leaves.
class RecapScreen extends ConsumerStatefulWidget {
  const RecapScreen({required this.logId, super.key});

  final String logId;

  @override
  ConsumerState<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends ConsumerState<RecapScreen> with TickerProviderStateMixin {
  late final _play = AnimationController(vsync: this)..addStatusListener(_ended);
  late final _pull = AnimationController.unbounded(vsync: this, value: 0);

  /// Kept from the first look, so that a story does not change while it is told.
  RecapStory? _story;
  int _at = 0;

  /// When the finger came down, and for how long it stayed.
  Duration _downAt = Duration.zero, _held = Duration.zero;

  /// How many are on it. The story waits until the last one is gone.
  int _fingers = 0;

  /// The moments wait for a tap when movement is unwelcome or the screen is
  /// being read out.
  bool get _waits => Motion.reduced(context) || MediaQuery.accessibleNavigationOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _story ??= _tell();
    if (_story != null && _play.duration == null) _begin();
  }

  RecapStory? _tell() {
    final log = ref.read(myLogsProvider).where((log) => log.id == widget.logId).firstOrNull;
    if (log == null) return null;
    return RecapStory.of(
      log: log,
      trek: ref.read(trekByIdProvider(log.trekId)),
      // Not every trek: one that waits for approval cannot be found anywhere.
      treks: ref.read(liveTreksProvider),
      passport: ref.read(passportProvider),
    );
  }

  void _begin() {
    final moment = _story!.moments[_at];
    // Large letters take longer to read.
    final slower = MediaQuery.textScalerOf(context).scale(10) > 13 ? 1.35 : 1.0;
    _play
      ..duration = moment.lasts * slower
      ..value = Motion.reduced(context) ? 1 : 0;
    if (!Motion.reduced(context)) _play.forward();
  }

  void _ended(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_waits && _fingers == 0) _go(1);
  }

  void _go(int by) {
    final to = _at + by;
    if (to >= _story!.moments.length) return;
    if (to < 0) return _begin();
    setState(() => _at = to);
    _begin();
  }

  void _again() {
    setState(() => _at = 0);
    _begin();
  }

  void _leave() {
    // Gone already, by the phone's own back while a finger still pulled.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    context.canPop() ? context.pop() : context.go(Routes.journal);
  }

  void _hold(Duration at) {
    if (_fingers++ > 0) return;
    _downAt = at;
    _play.stop();
  }

  void _letGo(Duration at) {
    if (--_fingers > 0) return;
    _held = at - _downAt;
    if (!Motion.reduced(context) && !_play.isCompleted) _play.forward();
  }

  void _tapped(TapUpDetails details) {
    // A finger that lingered was holding the story, not turning the page.
    if (_held.inMilliseconds > 260) return;
    Haptics.tick();
    final left = details.localPosition.dx < MediaQuery.sizeOf(context).width * .3;
    _go(left ? -1 : 1);
  }

  void _pulled(DragUpdateDetails details) =>
      _pull.value = math.max(0, _pull.value + details.delta.dy);

  void _released(DragEndDetails details) {
    if (_pull.value > 130 || details.velocity.pixelsPerSecond.dy > 700) return _leave();
    _settle();
  }

  void _settle() => _pull.animateTo(0, duration: Motion.base, curve: Motion.ascend);

  @override
  void dispose() {
    _play.dispose();
    _pull.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final story = _story;
    if (story == null) return const _NotTheirs();
    final moment = story.moments[_at];
    final white = _isWhite(story, moment);
    final ink = white ? Colors.white : const Color(0xFF0E1D26);
    final isLast = moment == Moment.card;
    final still = Motion.reduced(context);
    final gestures = Semantics(
      label: 'Moment ${_at + 1} of ${story.moments.length}',
      onTapHint: isLast ? null : 'go on',
      onTap: isLast ? null : () => _go(1),
      onIncrease: isLast ? null : () => _go(1),
      onDecrease: _at == 0 ? null : () => _go(-1),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _hold(event.timeStamp),
        onPointerUp: (event) => _letGo(event.timeStamp),
        onPointerCancel: (event) => _letGo(event.timeStamp),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onTapUp: _tapped,
          onVerticalDragUpdate: _pulled,
          onVerticalDragEnd: _released,
          onVerticalDragCancel: _settle,
        ),
      ),
    );
    final told = AnimatedSwitcher(
      duration: still ? Motion.quick : const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOut,
      transitionBuilder: plainFade,
      layoutBuilder: (current, before) =>
          Stack(fit: StackFit.expand, children: [...before, ?current]),
      child: KeyedSubtree(key: ValueKey(moment), child: _view(story, moment, gestures)),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: white ? TrailTheme.overScene : TrailTheme.overPale,
        child: Scaffold(
          body: AnimatedBuilder(
            animation: _pull,
            builder: (context, child) {
              final down = clamp01(_pull.value / 420);
              return Transform.translate(
                offset: Offset(0, _pull.value * .6),
                child: Transform.scale(
                  scale: lerp(1, .84, down),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(lerp(0, 34, clamp01(down * 5))),
                    child: child,
                  ),
                ),
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                told,
                if (!isLast) gestures,
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 12,
                  left: Space.sideOf(context),
                  right: Space.sideOf(context) - 8,
                  child: Row(
                    children: [
                      Expanded(
                        child: ExcludeSemantics(
                          child: CustomPaint(
                            size: const Size(double.infinity, 16),
                            painter: _StagesPainter(story.moments.length, _at, _play, ink),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      RoundAction(
                        icon: Icons.close_rounded,
                        label: 'Close',
                        onScene: moment != Moment.card && moment != Moment.end || white,
                        onPressed: _leave,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isWhite(RecapStory story, Moment moment) => switch (moment) {
    Moment.start => SceneMoment.inkAt(story, story.startHour) == Colors.white,
    Moment.climb => true,
    Moment.height => false,
    Moment.spotted => SceneMoment.inkAt(story, 7.2) == Colors.white,
    Moment.end when !story.log.finished => SceneMoment.inkAt(story, 17.1) == Colors.white,
    Moment.end || Moment.card => context.palette.night,
  };

  Widget _view(RecapStory story, Moment moment, Widget gestures) => switch (moment) {
    Moment.start => StartMoment(story: story, play: _play),
    Moment.climb => ClimbMoment(story: story, play: _play),
    Moment.height => HeightMoment(story: story, play: _play),
    Moment.spotted => SpottedMoment(story: story, play: _play),
    Moment.end when !story.log.finished => TurnedMoment(story: story, play: _play),
    Moment.end => SealMoment(story: story, play: _play),
    Moment.card => CardMoment(story: story, onAgain: _again, gestures: gestures),
  };
}

/// How far the story has come, a bar for every moment.
class _StagesPainter extends CustomPainter {
  _StagesPainter(this.count, this.at, this.play, this.ink) : super(repaint: play);

  final int count, at;
  final Animation<double> play;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 5.0;
    final wide = (size.width - gap * (count - 1)) / count;
    final y = size.height / 2;
    for (var i = 0; i < count; i++) {
      final left = i * (wide + gap);
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, y - 2, wide, 4),
        const Radius.circular(2),
      );
      canvas.drawRRect(bar, Paint()..color = ink.withValues(alpha: .32));
      final done = i < at ? 1.0 : (i == at ? play.value : 0.0);
      if (done <= 0) continue;
      canvas
        ..save()
        ..clipRRect(bar)
        ..drawRect(Rect.fromLTWH(left, y - 2, wide * done, 4), Paint()..color = ink)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_StagesPainter old) => old.at != at || old.ink != ink || old.count != count;
}

/// Somebody else's walk, one that was taken out of the journal, or nobody is
/// signed in.
class _NotTheirs extends ConsumerWidget {
  const _NotTheirs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isIn = ref.watch(currentUserProvider) != null;
    return TrailPage(
      title: 'Recap',
      children: [
        EmptyState(
          title: isIn ? 'This walk is not in your journal' : 'Sign in to see this walk',
          message: isIn
              ? 'It was taken out, or it belongs to somebody else. Only the person who walked it '
                    'can see its story.'
              : 'The story of a walk is only for the person who walked it.',
          action: isIn ? 'Open your journal' : 'Sign in',
          onAction: () => context.push(isIn ? Routes.journal : Routes.signIn),
        ),
      ],
    );
  }
}
