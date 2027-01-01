import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/catalog/lessons_data.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/store/prepare.dart';
import '../../domain/domain.dart';
import 'lesson_trail.dart';

/// The lessons as a trail of stones through changing country. A stone is
/// painted once its quiz is passed, and the walker goes on to the next one.
class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  static const _scene = SceneSpec(
    seed: 23,
    land: Landform.alpine,
    ground: Ground.snow,
    flora: Flora.conifer,
    hour: 8,
    relief: .8,
    snowline: .7,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scores = ref.watch(learnProvider);
    final done = lessons.where((lesson) => scores.containsKey(lesson.id)).length;
    final night = context.palette.night;
    final first = Country.of(lessons.first.id);
    return TabPage(
      header: SceneHeader(
        scene: _scene,
        hour: night ? 19.6 : 8,
        title: 'Learn',
        detail: switch (done) {
          0 => '${lessons.length} short lessons, each with a quiz',
          _ when done == lessons.length => 'Every stone is painted',
          _ => '$done of ${lessons.length} stones painted',
        },
        height: 210,
        ridgeColor: TrailLandPainter.groundOf(first, night: night),
      ),
      slivers: [
        SliverToBoxAdapter(child: _Trail(scores)),
        SliverPadding(
          padding: Space.pageOf(context),
          sliver: SliverList.list(
            children: [
              const SectionTitle('When you need it'),
              TrailRow(
                icon: Icons.monitor_heart_outlined,
                title: 'Altitude check',
                detail: 'For when somebody does not feel well up there.',
                onTap: () => context.push(Routes.altitudeCheck),
              ),
              TrailRow(
                icon: Icons.call_outlined,
                title: 'Helplines',
                detail: 'Who to call, state by state.',
                onTap: () => context.push(Routes.helplines),
              ),
              TrailRow(
                icon: Icons.translate_rounded,
                title: 'What a leader’s letters mean',
                detail: [for (final course in Safety.certifications.take(3)) course.short]
                    .join(', '),
                onTap: () => showTrailSheet<void>(
                  context,
                  title: 'Courses for leaders',
                  builder: (_) => const _Courses(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Courses extends StatelessWidget {
  const _Courses();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final course in Safety.certifications)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${course.short}: ${course.name}', style: Type.bodyStrong.ink(context)),
              const SizedBox(height: 3),
              Text(course.about, style: Type.small.soft(context)),
            ],
          ),
        ),
    ],
  );
}

class _Trail extends StatefulWidget {
  const _Trail(this.scores);

  final Map<String, int> scores;

  @override
  State<_Trail> createState() => _TrailState();
}

class _TrailState extends State<_Trail> with SingleTickerProviderStateMixin {
  late final _walk = AnimationController.unbounded(vsync: this, value: _start);
  TrailLayout? _layout;
  bool _found = false;

  /// The first lesson not done yet, or the number of lessons.
  int get _next {
    final open = lessons.indexWhere((lesson) => !widget.scores.containsKey(lesson.id));
    return open < 0 ? lessons.length : open;
  }

  double get _goal => TrailLayout.before(_next);

  /// One stone back, so that they arrive as the page opens.
  double get _start => _goal - .6;

  static const _widest = 480.0;

  final _nextKey = GlobalKey();

  /// Brings the next stone into view when it is further down than a screen
  /// shows.
  void _find() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final there = _nextKey.currentContext;
    if (!mounted || there == null) return;
    glideIntoView(there, alignment: .55, duration: Motion.grand);
  });

  void _go({Duration wait = Duration.zero}) {
    if (Motion.reduced(context)) {
      _walk.value = _goal;
      return;
    }
    final far = (_goal - _walk.value).abs();
    _walk.animateTo(
      _goal,
      duration: wait + Duration(milliseconds: 500 + (far * 1300).round()),
      curve: wait == Duration.zero ? Motion.cross : const Interval(.35, 1, curve: Motion.cross),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_found) return;
    _found = true;
    _go();
    if (_next > 1) _find();
  }

  @override
  void didUpdateWidget(_Trail old) {
    super.didUpdateWidget(old);
    // The stone is painted first. Then it is time to move on.
    if (old.scores.length == widget.scores.length) return;
    _go(wait: const Duration(milliseconds: 900));
    _find();
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      final night = context.palette.night;
      // Any wider, and the trail would run through the words beside it.
      final side = math.max(Space.gutter, (width - _widest) / 2);
      final wordsWide = width - 2 * side - TrailLayout.stone - 8 - 14;
      final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5);
      final tall = [
        for (final (i, lesson) in lessons.indexed) _heightOf(context, lesson, i, wordsWide, scale),
      ];
      final leg = math.max(206.0, tall.reduce(math.max) + 96);
      if (_layout?.width != width || _layout?.leg != leg) {
        _layout = TrailLayout(width: width, leg: leg, count: lessons.length, side: side);
      }
      final layout = _layout!;
      Rect words(int i) => Rect.fromLTWH(
        TrailLayout.isLeft(i) ? width - side - wordsWide : side,
        layout.top(i) + 62,
        wordsWide,
        tall[i],
      );
      return SizedBox(
        height: layout.height,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  painter: TrailLandPainter(
                    layout,
                    [for (final lesson in lessons) Country.of(lesson.id)],
                    night: night,
                    words: [for (var i = 0; i < lessons.length; i++) words(i).inflate(6)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: TrailWalkerPainter(layout, _walk, night: night)),
              ),
            ),
            const Positioned(left: 0, right: 0, bottom: -1, height: 30, child: RidgeEdge(seed: 5)),
            for (final (i, lesson) in lessons.indexed) ...[
              if (i == _next) _sun(context, layout.foot(i)),
              Positioned(
                left: layout.foot(i).dx - TrailLayout.stone / 2,
                top: layout.foot(i).dy - TrailLayout.stone * 1.3,
                child: ExcludeSemantics(
                  child: GestureDetector(
                    onTap: () => _open(lesson),
                    child: _Stone(number: i + 1, score: widget.scores[lesson.id], lesson: lesson),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: words(i),
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: scale),
                  child: _Words(
                    key: i == _next ? _nextKey : null,
                    lesson: lesson,
                    score: widget.scores[lesson.id],
                    next: i == _next,
                    toRight: !TrailLayout.isLeft(i),
                    onTap: () => _open(lesson),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );

  void _open(Lesson lesson) => context.push(Routes.lesson(lesson.id));

  Widget _sun(BuildContext context, Offset foot) {
    final sun = context.palette.sun;
    return Positioned(
      left: foot.dx + 4,
      top: foot.dy - TrailLayout.stone * 1.3 - 22,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(shape: BoxShape.circle, color: sun),
      ),
    );
  }

  double _heightOf(BuildContext context, Lesson lesson, int i, double width, TextScaler scale) {
    double tall(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style.asThePhoneHasIt(context)),
        textDirection: TextDirection.ltr,
        textScaler: scale,
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final words =
        tall(lesson.title, _Words.title) +
        tall(_Words.stateOf(lesson, widget.scores[lesson.id]), _Words.small) +
        9;
    // The button grows with its letters.
    return i == _next
        ? math.max(words, 46) + 10 + math.max(54, scale.scale(17) * 1.4 + 32)
        : math.max(words, 74);
  }
}

class _Stone extends StatelessWidget {
  const _Stone({required this.number, required this.score, required this.lesson});

  final int number;
  final int? score;
  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final done = score != null;
    return RoadStone(
      cap: context.palette.sun,
      width: TrailLayout.stone,
      unpainted: !done,
      seed: number * 5 + 1,
      onCap: done ? const Icon(Icons.check_rounded, color: StonePaint.ink) : null,
      child: Text(
        '$number',
        textScaler: TextScaler.noScaling,
        style: Type.figure(34).copyWith(color: done ? StonePaint.ink : context.palette.ink),
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words({
    required this.lesson,
    required this.score,
    required this.next,
    required this.toRight,
    required this.onTap,
    super.key,
  });

  final Lesson lesson;
  final int? score;
  final bool next, toRight;
  final VoidCallback onTap;

  static final title = Type.title, small = Type.smallStrong;

  static String stateOf(Lesson lesson, int? score) => switch (score) {
    final score? => 'Best score $score of ${lesson.quiz.length}',
    null => '${lesson.minutes} min, ${Format.plural(lesson.quiz.length, 'question')}',
  };

  @override
  Widget build(BuildContext context) {
    final state = stateOf(lesson, score);
    return Column(
      crossAxisAlignment: toRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: next ? 0 : 1,
          child: Pressable(
            onTap: onTap,
            label: '${lesson.title}. $state${next ? '. Next' : ''}',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46, minWidth: double.infinity),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: toRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title,
                    textAlign: toRight ? TextAlign.end : TextAlign.start,
                    style: title.ink(context),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    state,
                    textAlign: toRight ? TextAlign.end : TextAlign.start,
                    style: small.ink(context),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (next) ...[
          const SizedBox(height: 10),
          SunButton(label: 'Start', onPressed: onTap, expand: false),
        ],
      ],
    );
  }
}
