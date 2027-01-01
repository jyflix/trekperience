import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/space.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/clock.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/domain.dart';
import 'check_result.dart';
import 'check_steps.dart';
import 'go_down.dart';
import 'posture.dart';
import 'sos_ready.dart';
import 'symptom_check.dart';
import 'trail_plan.dart';
import 'trail_scene.dart';

/// Where the check has got to. The questions themselves are one step each.
enum _Step { signs, hours, questions, result, goDown }

/// A calm look at how somebody is doing, high up. The signs that cannot wait
/// come first and end it at once; then four questions, one at a time, while the
/// figure on the rock sits the way the answers feel.
class AltitudeCheckScreen extends ConsumerStatefulWidget {
  const AltitudeCheckScreen({super.key});

  @override
  ConsumerState<AltitudeCheckScreen> createState() => _AltitudeCheckScreenState();
}

class _AltitudeCheckScreenState extends ConsumerState<AltitudeCheckScreen>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();

  /// Lets an answer sink in before the next question comes.
  late final _pause = AnimationController(vsync: this, duration: const Duration(milliseconds: 620))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _goOn();
    });

  _Step _step = _Step.signs;
  int _question = 0;
  bool _isEarly = false;
  final _answers = <Question, int>{};

  /// What the sign that ended the check can be. Null when the score did.
  RedFlag? _flag;

  @override
  void dispose() {
    _pause.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _to(_Step step, {int question = 0}) {
    setState(() {
      _step = step;
      _question = question;
    });
    if (!_scroll.hasClients || _scroll.offset == 0) return;
    Motion.reduced(context)
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Motion.base, curve: Motion.ascend);
  }

  void _answer(int level) {
    if (_pause.isAnimating) return;
    setState(() => _answers[Question.values[_question]] = level);
    Haptics.tap();
    _pause.forward(from: 0);
  }

  void _goOn() {
    if (_question < Question.values.length - 1) {
      _to(_Step.questions, question: _question + 1);
      return;
    }
    final score = scoreOf(_answers);
    final live = ref.read(myLiveTrekProvider);
    ref
        .read(symptomChecksProvider.notifier)
        .add(
          SymptomCheck(
            at: ref.read(clockProvider)(),
            score: score,
            isEarly: _isEarly,
            altitudeM: live.isOn && !live.simulated && live.altitudeM > 0 ? live.altitudeM : null,
          ),
        );
    Haptics.land();
    _flag = null;
    _to(score.severity == AmsSeverity.severe ? _Step.goDown : _Step.result);
  }

  /// One step back. From an answer that has been given there is no way back to
  /// it: that check is written down, and the next one is a new one.
  void _back() {
    _pause.stop();
    switch (_step) {
      case _Step.hours:
        _to(_Step.signs);
      case _Step.questions when _question == 0:
        _to(_Step.hours);
      case _Step.questions:
        _to(_Step.questions, question: _question - 1);
      case _Step.goDown when _flag != null:
        _to(_Step.signs);
      case _Step.signs || _Step.result || _Step.goDown:
        _leave();
    }
  }

  bool get _leaves =>
      _step == _Step.signs || _step == _Step.result || (_step == _Step.goDown && _flag == null);

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.trail);

  void _again() {
    _answers.clear();
    _to(_Step.signs);
  }

  Posture get _posture {
    double of(Question question) => (_answers[question] ?? 0) / 3;
    return Posture(
      head: of(Question.headache),
      stomach: of(Question.stomach),
      slump: of(Question.fatigue),
      sway: of(Question.dizziness),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final hour = now.hour + now.minute / 60;
    final offer = ref.watch(trailOfferProvider);
    // Only somewhere they are, never somewhere they will be.
    final scene = offer?.dayNumber == null ? EmptyState.quiet : offer!.trek.scene;
    final light = Light.at(hour, scene.air);
    final isShort = WalkScene.isShort(context);
    final down = _step == _Step.goDown;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(scene, hour),
      child: PopScope(
        canPop: _leaves,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _back();
        },
        child: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SceneHeader(
                      scene: scene,
                      hour: hour,
                      moonPhase: moonPhaseAt(now),
                      height: isShort ? 214 : 258,
                      title: 'Altitude check',
                      detail: switch (_step) {
                        _Step.signs => 'First, the signs that cannot wait',
                        _Step.questions => 'Question ${_question + 1} of ${Question.values.length}',
                        _ => null,
                      },
                      onBack: Navigator.of(context).canPop() || !_leaves ? _back : null,
                      foot: down
                          ? GoingDown(light: light, height: isShort ? 56 : 74)
                          : Align(
                              alignment: Alignment.bottomRight,
                              child: Sitter(
                                posture: _posture,
                                light: light,
                                height: isShort ? 88 : 122,
                              ),
                            ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(Space.gutter, 8, Space.gutter, 32),
                      sliver: SliverToBoxAdapter(
                        child: AnimatedSwitcher(
                          duration: Motion.settle,
                          switchInCurve: const Interval(.25, 1, curve: Motion.ascend),
                          switchOutCurve: const Interval(.7, 1),
                          layoutBuilder: (now, before) => Stack(
                            alignment: Alignment.topLeft,
                            children: [
                              // What leaves must not hold the page open.
                              for (final old in before)
                                Positioned(top: 0, left: 0, right: 0, child: old),
                              ?now,
                            ],
                          ),
                          child: KeyedSubtree(key: ValueKey((_step, _question)), child: _page()),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_dock() case final button?) BottomDock(child: button),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page() => switch (_step) {
    _Step.signs => SignsStep(
      onNone: () => _to(_Step.hours),
      onSign: (flag) {
        Haptics.strike();
        _flag = flag;
        _to(_Step.goDown);
      },
    ),
    _Step.hours => HoursStep(
      onPicked: ({required isEarly}) {
        _isEarly = isEarly;
        _to(_Step.questions);
      },
    ),
    _Step.questions => QuestionStep(
      question: Question.values[_question],
      picked: _answers[Question.values[_question]],
      onPicked: _answer,
    ),
    _Step.result => CheckResult(onAgain: _again),
    _Step.goDown => GoDown(flag: _flag, score: _flag == null ? scoreOf(_answers) : null),
  };

  Widget? _dock() => switch (_step) {
    _Step.goDown => const Call112(),
    _Step.result => ResultButton(onDone: _leave),
    _Step.signs || _Step.hours || _Step.questions => null,
  };
}
