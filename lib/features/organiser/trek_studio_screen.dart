import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/open_route.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/studio_draft.dart';
import '../../domain/domain.dart';
import '../../domain/studio/studio_scene.dart';
import 'studio_check.dart';
import 'studio_parts.dart';
import 'studio_safety.dart';
import 'studio_scenery.dart';
import 'studio_season.dart';
import 'studio_send.dart';
import 'studio_walk.dart';
import 'studio_where.dart';
import 'studio_words.dart';
import 'studio_world.dart';

/// Writes a new trek. The world on top is made from the answers, and the page
/// begins where the walk's own ridge ends.
class TrekStudioScreen extends ConsumerStatefulWidget {
  const TrekStudioScreen({super.key});

  @override
  ConsumerState<TrekStudioScreen> createState() => _TrekStudioScreenState();
}

class _TrekStudioScreenState extends ConsumerState<TrekStudioScreen> {
  final _scroll = ScrollController();
  final _dice = math.Random();
  late int? _openDay = ref.read(studioDraftProvider).days.first.key;
  Trek? _sent;

  /// Goes up when the whole draft is swapped, so that the fields start over.
  int _life = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  StudioDraftNotifier get _store => ref.read(studioDraftProvider.notifier);

  void _go(StudioStep step, {int? day}) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (day != null) setState(() => _openDay = day);
    _store.go(step);
    _scroll.glideTo(0, curve: Motion.ascend);
  }

  void _clear() {
    final was = ref.read(studioDraftProvider);
    _store.clear();
    setState(() {
      _life++;
      _openDay = 1;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    showToast(
      context,
      'The page is empty again.',
      action: 'Undo',
      onAction: undoing(context, (store) {
        store.read(studioDraftProvider.notifier).put(was);
        if (mounted) setState(() => _life++);
      }),
    );
  }

  void _send() {
    final draft = ref.read(studioDraftProvider);
    final gaps = gapsIn(draft);
    if (gaps.isNotEmpty) {
      Haptics.land();
      final first = gaps.first;
      if (first.step != StudioStep.send) _go(first.step, day: first.day);
      showToast(context, first.words, icon: Icons.edit_outlined);
      return;
    }
    final trek = attempt(
      context,
      () => ref.read(approvalsProvider.notifier).submitTrek(draft.toTrek(), note: draft.note),
    );
    if (trek == null) return;
    Haptics.strike();
    setState(() => _sent = trek);
    _store.clear();
    // What could still be undone was part of a draft that is on its way now.
    dropToasts(ScaffoldMessenger.of(context));
  }

  @override
  Widget build(BuildContext context) {
    if (_sent case final sent?) return SentView(sent);
    final draft = ref.watch(studioDraftProvider);
    final gaps = gapsIn(draft);
    final step = draft.step;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        if (!popped || ref.read(waitingDraftProvider) == null) return;
        // A shortcut or a tab takes the page away while the pages are built, which
        // is no time for a message. What is above them is still there afterwards.
        final above = aboveThePages(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (above.mounted) {
            showToast(above, 'Your draft is kept. You find it under Your treks.');
          }
        });
      },
      child: Scaffold(
        bottomNavigationBar: typing ? null : BottomDock(child: _dock(draft, gaps)),
        body: CustomScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            _world(context, draft, gaps, typing: typing),
            SliverToBoxAdapter(
              child: Padding(
                padding: Space.pageOf(context).copyWith(top: 14, bottom: 40),
                child: Ascend(key: ValueKey((_life, step)), child: _page(draft, gaps)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _world(
    BuildContext context,
    StudioDraft draft,
    List<StudioGap> gaps, {
    required bool typing,
  }) {
    final top = MediaQuery.paddingOf(context).top;
    final room = MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom;
    final walking = draft.step == StudioStep.walk;
    final tight = room < 700;
    final (open, shut) = switch (draft.step) {
      StudioStep.walk => tight ? (190.0, 96.0) : (262.0, 176.0),
      StudioStep.scene => tight ? (230.0, 150.0) : (330.0, 236.0),
      _ => tight ? (168.0, 84.0) : (222.0, 88.0),
    };
    final (from, to) = _stretch(draft);
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: Offset(typing ? shut : open, shut)),
      duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
      curve: Motion.ascend,
      builder: (context, size, world) => SliverPersistentHeader(
        pinned: true,
        delegate: _WorldDelegate(
          max: top + math.max(size.dx, size.dy) + _Steps.height,
          min: top + size.dy + _Steps.height,
          child: world!,
        ),
      ),
      child: ColoredBox(
        color: context.palette.ground,
        child: Column(
          children: [
            Expanded(
              child: StudioWorld(
                scene: draft.scene,
                name: draft.name.trim(),
                devanagari: draft.devanagari.trim(),
                route: draft.route,
                full: top + 340,
                ridge: walking ? 1 : 0,
                fromKm: walking ? from : null,
                toKm: walking ? to : null,
                feet: ref.feet,
                onBack: context.canPop() ? () => Navigator.of(context).maybePop() : null,
                actions: [
                  if (draft.step == StudioStep.scene)
                    RoundAction(
                      icon: Icons.casino_outlined,
                      label: 'Roll another world',
                      onScene: true,
                      onPressed: () {
                        Haptics.land();
                        _store.change((d) => d.copyWith(ownScene: () => rollScene(d.scene, _dice)));
                      },
                    ),
                ],
              ),
            ),
            _Steps(draft: draft, gaps: gaps, onStep: _go),
          ],
        ),
      ),
    );
  }

  /// Where on the walk the open day lies.
  (double?, double?) _stretch(StudioDraft draft) {
    var km = 0.0;
    for (final day in draft.days) {
      final walked = day.byRoad ? 0.0 : day.km ?? 0;
      if (day.key == _openDay) return (km, km + walked);
      km += walked;
    }
    return (null, null);
  }

  Widget _page(StudioDraft draft, List<StudioGap> gaps) {
    final change = _store.change;
    final here = [
      for (final gap in gaps)
        if (gap.step == draft.step && gap.day == null) gap,
    ];
    final silent =
        draft.step == StudioStep.scene || here.isEmpty && gaps.any((gap) => gap.step == draft.step);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(draft.step.title, style: Type.title.ink(context))),
        switch (draft.step) {
          StudioStep.where => WhereStep(draft: draft, change: change),
          StudioStep.walk => WalkStep(
            draft: draft,
            change: change,
            openDay: _openDay,
            onOpen: (day) => setState(() => _openDay = day),
          ),
          StudioStep.months => MonthsStep(draft: draft, change: change),
          StudioStep.safety => SafetyStep(draft: draft, change: change),
          StudioStep.words => WordsStep(draft: draft, change: change),
          StudioStep.scene => SceneStep(draft: draft, change: change),
          StudioStep.send => SendStep(draft: draft, change: change, onStep: _go, onClear: _clear),
        },
        if (!silent && draft.step != StudioStep.send) StillMissing(here),
      ],
    );
  }

  Widget _dock(StudioDraft draft, List<StudioGap> gaps) {
    if (draft.step != StudioStep.send) {
      final next = StudioStep.values[draft.step.index + 1];
      return SunButton(label: 'Next: ${next.label.toLowerCase()}', onPressed: () => _go(next));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gaps.isNotEmpty) ...[
          Text(
            '${Format.plural(gaps.length, 'thing is', 'things are')} still missing.',
            style: Type.small.soft(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
        ],
        SunButton(
          label: gaps.isEmpty ? 'Send it to an admin' : 'Show me the first',
          onPressed: _send,
        ),
      ],
    );
  }
}

class _WorldDelegate extends SliverPersistentHeaderDelegate {
  const _WorldDelegate({required this.max, required this.min, required this.child});

  final double max, min;
  final Widget child;

  @override
  double get maxExtent => max;

  @override
  double get minExtent => min;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_WorldDelegate old) => old.max != max || old.min != min || old.child != child;
}

/// The pages in a row under the ridge, each with a tick once it is complete.
class _Steps extends StatefulWidget {
  const _Steps({required this.draft, required this.gaps, required this.onStep});

  static const height = 58.0;

  final StudioDraft draft;
  final List<StudioGap> gaps;
  final ValueChanged<StudioStep> onStep;

  @override
  State<_Steps> createState() => _StepsState();
}

class _StepsState extends State<_Steps> {
  final _keys = {for (final step in StudioStep.values) step: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _reveal(Duration.zero);
  }

  @override
  void didUpdateWidget(_Steps old) {
    super.didUpdateWidget(old);
    if (old.draft.step != widget.draft.step) _reveal(Motion.settle);
  }

  void _reveal(Duration duration) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final chip = _keys[widget.draft.step]?.currentContext;
    if (!mounted || chip == null) return;
    glideIntoView(chip, alignment: .5, duration: duration, curve: Motion.ascend);
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _Steps.height,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: Space.pageOf(context),
        child: Row(
          children: [
            for (final step in StudioStep.values)
              Padding(
                key: _keys[step],
                padding: const EdgeInsets.only(right: 8),
                child: PickChip(
                  label: step.label,
                  picked: step == widget.draft.step,
                  icon: step != widget.draft.step && _isDone(step) ? Icons.check_rounded : null,
                  onTap: () => widget.onStep(step),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// The scene is never wrong, so it only counts once somebody has looked.
  bool _isDone(StudioStep step) =>
      widget.draft.seen.contains(step) && !widget.gaps.any((gap) => gap.step == step);
}
