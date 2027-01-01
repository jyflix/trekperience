import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'large_text.dart';
import 'match_land.dart';
import 'match_results.dart';
import 'match_rules.dart';
import 'quiz_controls.dart';
import 'quiz_land.dart';

/// "Which trek should I do?"
///
/// The scene is the answer so far: every reply changes the land, and a day
/// passes while you reply. The last question comes at night, in camp. When the
/// night is over you stand in front of the trek that suits you best.
class MatchQuizScreen extends ConsumerStatefulWidget {
  const MatchQuizScreen({super.key});

  @override
  ConsumerState<MatchQuizScreen> createState() => _MatchQuizScreenState();
}

enum _Step {
  days(6.4, 'How many days do you have?', 'Days on the trail, not the journey there.'),
  month(9.5, 'When would you go?', null),
  wishes(13, 'What do you want to see?', 'Pick as many as you like.'),
  legs(16.2, 'How much do you walk these days?', null),
  home(18.2, 'Where do you start from?', 'So that a short trip can stay close to home.'),
  slept(
    20.6,
    'What is the highest place you have slept?',
    'Nights count. Passes you only drove over do not.',
  );

  const _Step(this.hour, this.question, this.hint);

  /// The time of day it is asked at.
  final double hour;
  final String question;
  final String? hint;
}

class _MatchQuizScreenState extends ConsumerState<MatchQuizScreen>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();

  /// A breath between an answer and the next question, so that the land can be
  /// seen to answer first.
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  late final int _thisMonth = ref.read(clockProvider)().month;
  _Step _step = _Step.days;
  bool _forward = true;

  int? _days;
  late int _month = _thisMonth;
  Set<Wish> _wishes = const {};
  Legs? _legs;
  Home? _home;
  Slept? _slept;

  List<TrekMatch>? _matches;

  @override
  void initState() {
    super.initState();
    _fromProfile();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _breath.dispose();
    super.dispose();
  }

  /// What someone has already told us need not be asked twice. They still see
  /// it and can change it.
  void _fromProfile() {
    final me = ref.read(currentUserProvider);
    if (me == null) return;
    _legs = me.experience != Experience.first
        ? Legs.trekked
        : (me.fitness.activeDays >= 4 ? Legs.strong : null);
    _slept = switch (me.fitness.highestSleptM) {
      0 => null,
      <= 1000 => Slept.plains,
      <= 2500 => Slept.hills,
      <= 3500 => Slept.high,
      _ => Slept.veryHigh,
    };
  }

  bool get _answered => switch (_step) {
    _Step.days => _days != null,
    _Step.month || _Step.wishes => true,
    _Step.legs => _legs != null,
    _Step.home => _home != null,
    _Step.slept => _slept != null,
  };

  MatchAnswers get _answers => MatchAnswers(
    days: _days!,
    month: _month,
    wishes: _wishes,
    legs: _legs!,
    home: _home!,
    slept: _slept!,
  );

  void _answer(VoidCallback set) {
    setState(set);
    // Someone using a screen reader moves on when they are ready.
    if (MediaQuery.accessibleNavigationOf(context)) return;
    final asked = _step;
    _breath.forward(from: 0).orCancel.then((_) {
      if (mounted && _step == asked) _next();
    }, onError: (_) {});
  }

  void _next() {
    _breath.stop();
    _top();
    setState(() {
      _forward = true;
      if (_step == _Step.values.last) {
        _matches = findMatches(ref.read(liveTreksProvider), _answers);
        Haptics.land();
      } else {
        _step = _Step.values[_step.index + 1];
      }
    });
  }

  void _back() {
    _breath.stop();
    if (_matches == null && _step == _Step.values.first) return _leave();
    _top();
    setState(() {
      _forward = false;
      _matches == null ? _step = _Step.values[_step.index - 1] : _matches = null;
    });
  }

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.home);

  void _again() {
    _top();
    setState(() {
      _forward = false;
      _matches = null;
      _step = _Step.days;
      _days = null;
      _month = _thisMonth;
      _wishes = const {};
      _home = null;
      _legs = _slept = null;
      _fromProfile();
    });
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  SceneSpec get _scene {
    final matches = _matches;
    if (matches != null && matches.isNotEmpty) return matches.first.trek.scene;
    return landFor(
      month: _month,
      wishes: _wishes,
      legs: _legs,
      home: _home,
      camp: _step == _Step.slept,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final c = context.palette;
    final matches = _matches;
    final done = matches != null;
    final scene = _scene;
    final tall = (size.height * (largeText(context) ? .3 : .43)).clamp(190.0, 430.0);
    return PopScope(
      canPop: !done && _step == _Step.values.first,
      onPopInvokedWithResult: (left, _) {
        if (!left) _back();
      },
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: tall,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              QuizLand(
                                scene: scene,
                                hour: done ? scene.hour : _step.hour,
                                closeness: done ? 1 : closenessFor(_days, scene.land),
                                walked: done ? .96 : (_step.index + 1) / 8,
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: -1,
                                child: RidgeEdge(color: c.ground, seed: 11),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: Motion.settle,
                          reverseDuration: Motion.quick,
                          switchInCurve: const Interval(.28, 1, curve: Motion.ascend),
                          layoutBuilder: (now, before) =>
                              Stack(alignment: Alignment.topCenter, children: [...before, ?now]),
                          transitionBuilder: _walkOn,
                          child: matches == null ? _question() : _results(matches),
                        ),
                      ],
                    ),
                  ),
                ),
                BottomDock(child: matches == null ? _onward() : _open(matches)),
              ],
            ),
            _Bar(
              scroll: _scroll,
              covers: tall,
              title: matches == null
                  ? 'Question ${_step.index + 1} of ${_Step.values.length}'
                  : matches.firstOrNull?.trek.name ?? '',
              leaves: !done && _step == _Step.values.first,
              onBack: _back,
              onLeave: _leave,
            ),
          ],
        ),
      ),
    );
  }

  /// Questions come towards you from where you are heading and drop behind.
  Widget _walkOn(Widget child, Animation<double> a) {
    final still = Motion.reduced(context);
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final leaving = a.status == AnimationStatus.reverse;
          final side = _forward == leaving ? -1 : 1;
          return Transform.translate(
            offset: Offset(still ? 0 : 60.0 * side * (1 - a.value), 0),
            child: child,
          );
        },
        child: child,
      ),
    );
  }

  Widget _question() => Padding(
    key: ValueKey(_step),
    padding: const EdgeInsets.fromLTRB(Space.gutter, 6, Space.gutter, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            _step.question,
            style: Type.title.copyWith(fontSize: 25, color: context.palette.ink),
          ),
        ),
        if (_step.hint case final hint?) ...[
          const SizedBox(height: 5),
          Text(hint, style: Type.small.soft(context)),
        ],
        const SizedBox(height: 15),
        _options(),
      ],
    ),
  );

  Widget _options() {
    String height(int metres) => ref.altitude(metres);
    return switch (_step) {
      _Step.days => ChoiceList(
        options: const {
          1: 'One day',
          2: 'A weekend',
          5: 'Up to five days',
          7: 'A week',
          30: 'More than a week',
        },
        picked: _days,
        onPick: (days) => _answer(() => _days = days),
      ),
      _Step.month => MonthGrid(
        month: _month,
        now: _thisMonth,
        onPick: (month) => setState(() => _month = month),
      ),
      _Step.wishes => WishGrid(
        picked: _wishes,
        onToggle: (wish) => setState(
          () =>
              _wishes = _wishes.contains(wish) ? ({..._wishes}..remove(wish)) : {..._wishes, wish},
        ),
      ),
      _Step.legs => ChoiceList(
        options: {for (final legs in Legs.values) legs: legs.label},
        picked: _legs,
        onPick: (legs) => _answer(() => _legs = legs),
      ),
      _Step.home => ChoiceList(
        options: {for (final home in Home.values) home: home.label},
        picked: _home,
        onPick: (home) => _answer(() => _home = home),
      ),
      _Step.slept => ChoiceList(
        options: {
          Slept.plains: 'In the plains',
          Slept.hills: 'In the hills, below ${height(2500)}',
          Slept.high: 'Between ${height(2500)} and ${height(3500)}',
          Slept.veryHigh: 'Above ${height(3500)}',
        },
        picked: _slept,
        onPick: (slept) => setState(() => _slept = slept),
      ),
    };
  }

  /// The road so far and the way on.
  Widget _onward() {
    final progress = QuizProgress(step: _step.index, steps: _Step.values.length);
    final next = SunButton(
      label: _step == _Step.values.last ? 'Show my treks' : 'Next',
      onPressed: _answered ? _next : null,
    );
    return largeText(context)
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [progress, const SizedBox(height: 10), next],
          )
        : Row(
            children: [
              progress,
              const SizedBox(width: 18),
              Expanded(child: next),
            ],
          );
  }

  Widget _open(List<TrekMatch> matches) => matches.isEmpty
      ? SunButton(label: 'Start again', onPressed: _again)
      : SunButton(
          label: 'See ${matches.first.trek.name}',
          onPressed: () => context.push(Routes.trek(matches.first.trek.id)),
        );

  Widget _results(List<TrekMatch> matches) => KeyedSubtree(
    key: const ValueKey('results'),
    child: matches.isEmpty
        ? Padding(
            padding: const EdgeInsets.fromLTRB(Space.gutter, 10, Space.gutter, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: Ascend.all([
                Text('No trek to suggest', style: Type.display.ink(context)),
                const SizedBox(height: 8),
                Text(
                  'Nothing on the list suits ${Format.month(_month)} and these answers. '
                  'Try another month.',
                  style: Type.body.soft(context),
                ),
              ]),
            ),
          )
        : MatchResults(matches: matches, answers: _answers, onAgain: _again),
  );
}

/// The way back. It floats on the scene, and once the scene has scrolled away
/// it gets a bar of its own so that nothing runs underneath it.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.scroll,
    required this.covers,
    required this.title,
    required this.leaves,
    required this.onBack,
    required this.onLeave,
  });

  final ScrollController scroll;

  /// The height of the scene above the page.
  final double covers;
  final String title;

  /// Whether going back leaves the quiz.
  final bool leaves;
  final VoidCallback onBack;

  /// Straight out, for someone who would otherwise go back through every
  /// question.
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final pad = MediaQuery.paddingOf(context);
    final height = pad.top + 62;
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) {
        final gone = scroll.hasClients ? scroll.offset - (covers - height - 24) : -1.0;
        final t = clamp01(gone / 24);
        // Its name follows once the heading has gone under.
        final named = clamp01((gone - 90) / 24);
        return AnnotatedRegion(
          value: t > .5 ? TrailTheme.bars(c) : TrailTheme.overScene,
          child: Container(
            height: height,
            color: c.ground.withValues(alpha: t),
            padding: EdgeInsets.fromLTRB(Space.gutter, pad.top + 8, Space.gutter, 0),
            alignment: Alignment.topLeft,
            child: Row(
              children: [
                RoundAction(
                  icon: leaves ? Icons.close_rounded : Icons.arrow_back_rounded,
                  label: leaves ? 'Close' : 'Back',
                  onPressed: onBack,
                  onScene: t < .5,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: named,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.heading.ink(context),
                      ),
                    ),
                  ),
                ),
                if (!leaves)
                  RoundAction(
                    icon: Icons.close_rounded,
                    label: 'Close',
                    onPressed: onLeave,
                    onScene: t < .5,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
