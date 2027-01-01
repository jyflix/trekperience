import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/scenery/noise.dart' show smoothstep;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/trail_mark.dart';
import '../../core/util/format.dart';
import '../../data/store/session.dart';
import '../../data/store/treks.dart';
import 'climb_line.dart';
import 'climb_view.dart';
import 'climb_world.dart';
import 'travelling_text.dart';

/// The welcome: one climb from the last village to the summit, made with one
/// finger. What the app does is said on the way up.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with TickerProviderStateMixin {
  late final _climb = AnimationController(vsync: this, upperBound: ClimbWorld.last);

  /// Covers the jump between two stops when nothing may travel.
  late final _clear = AnimationController(vsync: this, duration: Motion.quick, value: 1);

  /// The stop we stand at or are on our way to.
  int _goal = 0;

  static const _top = 3;
  static const _pace = SpringDescription(mass: 1, stiffness: 70, damping: 16.8);

  @override
  void dispose() {
    _climb.dispose();
    _clear.dispose();
    super.dispose();
  }

  Future<void> _go(int stop) async {
    final to = stop.clamp(0, _top);
    if (to != _goal) setState(() => _goal = to);
    if (Motion.reduced(context)) {
      if (_climb.value == to) return;
      await _clear.reverse();
      if (!mounted) return;
      _climb.value = to.toDouble();
      await _clear.forward();
      return;
    }
    final far = (to - _climb.value).abs();
    await _climb
        .animateTo(
          to.toDouble(),
          duration: Duration(milliseconds: (900 + 500 * far).round()),
          curve: Motion.cross,
        )
        .orCancel
        .then((_) => Haptics.land(), onError: (_) {});
  }

  void _drag(DragUpdateDetails d) {
    if (Motion.reduced(context)) return;
    _climb.value -= (d.delta.dx + d.delta.dy) / (MediaQuery.sizeOf(context).width * .86);
  }

  void _release(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    final pace = -(v.dx + v.dy) / (MediaQuery.sizeOf(context).width * .86);
    if (Motion.reduced(context)) {
      if (pace.abs() > .3) _go(_goal + pace.sign.toInt());
      return;
    }
    final to = (_climb.value + pace * .28).round().clamp(_goal - 1, _goal + 1).clamp(0, _top);
    if (to != _goal) setState(() => _goal = to);
    _climb
        .animateWith(SpringSimulation(_pace, _climb.value, to.toDouble(), pace))
        .orCancel
        .then((_) => Haptics.land(), onError: (_) {});
  }

  void _leave() {
    final session = ref.read(sessionProvider);
    if (session.isSignedIn) {
      context.canPop() ? context.pop() : context.go(Routes.home);
      return;
    }
    ref.read(sessionProvider.notifier).finishWelcome();
    context.go(Routes.signIn);
  }

  @override
  Widget build(BuildContext context) {
    final again = ref.watch(sessionProvider.select((s) => s.isSignedIn));
    final treks = ref.watch(liveTreksProvider.select((t) => t.length));
    final pad = MediaQuery.paddingOf(context);
    final atTop = _goal == _top;
    // Large letters on a small phone cover the view, so it steps back for them.
    final crowded =
        MediaQuery.textScalerOf(context).scale(100) > 125 ||
        MediaQuery.sizeOf(context).height < 620;
    final stops = [
      (
        'India, one milestone at a time',
        'For your first walk in the hills, for your fiftieth, and for the people who lead them.',
      ),
      (
        'Find a trek that fits',
        '$treks treks from Kashmir to the Andamans. Choose by month, by height and by how fit you are today.',
      ),
      (
        'Walk with people who look after you',
        'Health rounds, headcounts, and 112 within two taps. This is a demo: its leaders are sample '
            'people, and an SOS reaches nobody else.',
      ),
      (
        'Every trek leaves a stamp',
        'In your passport, in your journal, and in the stories you tell at the campfire.',
      ),
    ];
    return AnnotatedRegion(
      value: atTop && !crowded ? TrailTheme.bars(Palette.day) : TrailTheme.overScene,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1A3C),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _climb.stop(),
          onPanUpdate: _drag,
          onPanEnd: _release,
          child: FadeTransition(
            opacity: _clear,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClimbView(climb: _climb),
                crowded ? const ColoredBox(color: Color(0xB80E1A3C)) : _Shade(_climb),
                if (atTop)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: PrayerFlags(height: 90, flags: 13, sag: .12),
                  ),
                Padding(
                  padding: EdgeInsets.only(top: pad.top + 8, bottom: pad.bottom + 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: Space.pageOf(context),
                        child: _TopBar(
                          hidden: atTop,
                          label: again ? 'Close' : 'Skip',
                          onLeave: _leave,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: Stack(
                          children: [
                            for (final (i, (title, body)) in stops.indexed)
                              ExcludeSemantics(
                                excluding: i != _goal,
                                child: IgnorePointer(
                                  ignoring: i != _goal,
                                  // Only moves when large letters need more
                                  // room than there is. Otherwise every drag
                                  // is for the climb.
                                  child: SingleChildScrollView(
                                    padding: Space.pageOf(context),
                                    child: _Words(
                                      climb: _climb,
                                      stop: i,
                                      title: title,
                                      body: body,
                                      // By the summit it is day, and white no longer reads.
                                      color: i == _top && !crowded ? Palette.day.ink : Colors.white,
                                      drop: i == _top && !crowded ? 46 : 0,
                                      roomy: !crowded,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: Space.pageOf(context),
                        child: _Progress(climb: _climb, goal: _goal, onStop: _go),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: Space.pageOf(context),
                        child: SunButton(
                          label: atTop ? (again ? 'Done' : 'Start') : 'Next',
                          onPressed: atTop ? _leave : () => _go(_goal + 1),
                        ),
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
}

/// Clouds drift behind the words, and in this shade white still reads on them.
/// At the summit the words are dark and the sky is clear.
class _Shade extends StatelessWidget {
  const _Shade(this.climb);

  final Animation<double> climb;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: FractionallySizedBox(
      alignment: Alignment.topCenter,
      heightFactor: .5,
      child: AnimatedBuilder(
        animation: climb,
        builder: (_, _) {
          final shade = const Color(0xFF0E1A3C)
              .withValues(alpha: .4 * (1 - smoothstep(2, 2.7, climb.value)));
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [shade, shade, shade.withValues(alpha: 0)],
                stops: const [0, .55, 1],
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// The app's name, a number to call, and the way out for people in a hurry.
/// They make room for the flags at the summit.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.hidden, required this.label, required this.onLeave});

  final bool hidden;
  final String label;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: hidden,
    child: ExcludeSemantics(
      excluding: hidden,
      child: AnimatedOpacity(
        opacity: hidden ? 0 : 1,
        duration: Motion.base,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              const TrailMark(height: 32),
              const Spacer(),
              // Help must not wait behind a welcome.
              _Word('Helplines', onTap: () => context.push(Routes.helplines)),
              const SizedBox(width: 20),
              _Word(label, onTap: onLeave),
            ],
          ),
        ),
      ),
    ),
  );
}

/// One word in the top bar to tap.
class _Word extends StatelessWidget {
  const _Word(this.word, {required this.onTap});

  final String word;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: word,
    child: Container(
      height: 48,
      constraints: const BoxConstraints(minWidth: 48),
      alignment: Alignment.centerRight,
      child: Text(word, style: Type.label.copyWith(color: Colors.white)),
    ),
  );
}

class _Words extends StatefulWidget {
  const _Words({
    required this.climb,
    required this.stop,
    required this.title,
    required this.body,
    required this.color,
    required this.drop,
    required this.roomy,
  });

  final Animation<double> climb;
  final int stop;
  final String title;
  final String body;
  final Color color;

  /// Room above, where something hangs.
  final double drop;

  /// Whether the lines can stop short of the peaks on the right.
  final bool roomy;

  @override
  State<_Words> createState() => _WordsState();
}

class _WordsState extends State<_Words> {
  late final _away = ValueNotifier<double>(widget.stop - widget.climb.value);

  @override
  void initState() {
    super.initState();
    widget.climb.addListener(_follow);
  }

  void _follow() => _away.value = (widget.stop - widget.climb.value).clamp(-1.0, 1.0);

  @override
  void dispose() {
    widget.climb.removeListener(_follow);
    _away.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: widget.drop),
        // Already the largest letters on the screen: they need not double too.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.roomy ? wide * .84 : wide),
            child: TravellingText(
              widget.title,
              style: Type.hero.copyWith(
                color: widget.color,
                fontSize: (wide * .1).clamp(30, 44),
                height: 1.04,
              ),
              away: _away,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.roomy ? wide * .74 : wide),
          child: TravellingText(
            widget.body,
            style: Type.body.copyWith(color: widget.color),
            away: _away,
            from: 2,
          ),
        ),
      ],
    );
  }
}

/// How high we are and how far it still goes.
class _Progress extends ConsumerWidget {
  const _Progress({required this.climb, required this.goal, required this.onStop});

  final Animation<double> climb;
  final int goal;
  final ValueChanged<int> onStop;

  static const _places = ['The last village', 'Pine forest', 'Camp', 'Summit'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    final scale = feet ? Format.metresToFeet : 1.0;
    return Semantics(
      container: true,
      slider: true,
      label: 'The climb',
      value: '${_places[goal]}, stop ${goal + 1} of ${_places.length}',
      increasedValue: goal < 3 ? _places[goal + 1] : null,
      decreasedValue: goal > 0 ? _places[goal - 1] : null,
      onIncrease: goal < 3 ? () => onStop(goal + 1) : null,
      onDecrease: goal > 0 ? () => onStop(goal - 1) : null,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            // The line needs room too, however large the letters are.
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .52),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedBuilder(
                      animation: climb,
                      builder: (_, _) => RollingNumber(
                        ClimbWorld.metres(climb.value) * scale,
                        style: Type.figure(34).copyWith(color: Colors.white),
                        suffix: feet ? ' ft' : ' m',
                        suffixStyle: Type.figure(19, weight: 560).copyWith(color: Colors.white),
                        duration: Duration.zero,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                // All four keep their room, so the line beside them never moves.
                Stack(
                  children: [
                    for (final (i, place) in _places.indexed)
                      AnimatedOpacity(
                        opacity: i == goal ? 1 : 0,
                        duration: Motion.base,
                        child: Text(
                          place,
                          style: Type.small.copyWith(color: const Color(0xFFD5DEEE)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: ClimbLine(climb: climb, onStop: onStop, done: context.palette.sun),
          ),
        ],
      ),
    );
  }
}
