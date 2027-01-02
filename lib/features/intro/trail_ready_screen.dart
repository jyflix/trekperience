import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/open_route.dart';
import '../../common/units.dart';
import '../../common/who_sees_health.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/guard.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'large_text.dart';
import 'painted_stone.dart';
import 'ready_draft.dart';
import 'ready_sheet.dart';
import 'ready_steps.dart';

/// Four steps that turn an explorer into a member, because a leader has to
/// know someone before they walk together. Every finished step is a brush
/// stroke on their own milestone.
class TrailReadyScreen extends ConsumerStatefulWidget {
  const TrailReadyScreen({this.step, this.trekId, super.key});

  /// Name of the [ReadyStep] to ask at once, for a button that already said
  /// which one it is.
  final String? step;

  /// The trek somebody wants to book, and needs this for. At the end the page
  /// leads there.
  final String? trekId;

  @override
  ConsumerState<TrailReadyScreen> createState() => _TrailReadyScreenState();
}

class _TrailReadyScreenState extends ConsumerState<TrailReadyScreen> {
  final _scroll = ScrollController();

  /// The strokes to show while a sheet hides the stone, so that the new one is
  /// painted when there is someone to see it.
  Set<ReadyStep>? _held;

  /// Between the last stroke and the moment the app says what it opened.
  bool _arriving = false;

  @override
  void initState() {
    super.initState();
    // Whoever has given every answer starts from those, not from a change they
    // thought better of some time ago.
    final me = ref.read(currentUserProvider);
    if (me != null && ReadyStep.nextFor(me) == null) ref.read(readyDraftsProvider).clear();
    final step = ReadyStep.values.asNameMap()[widget.step];
    if (step != null) WidgetsBinding.instance.addPostFrameCallback((_) => _askOnArrival(step));
  }

  /// The page first, then the question on top of it.
  Future<void> _askOnArrival(ReadyStep step) async {
    if (!mounted) return;
    final page = ModalRoute.of(context), arriving = page?.animation;
    if (arriving != null && !arriving.isCompleted) {
      final there = Completer<void>();
      void listen(AnimationStatus status) {
        if (!there.isCompleted && !status.isAnimating) there.complete();
      }

      arriving.addStatusListener(listen);
      await there.future;
      arriving.removeStatusListener(listen);
      // Somebody who turned back on the way is not asked, nor somebody who has
      // opened something else by now.
      if (!mounted || !arriving.isCompleted || !page!.isCurrent) return;
    }
    await _ask(step);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(ReadyStep step) async {
    // A paused account may look but not change anything. Say so before the
    // questions and not after them.
    final me = attempt(context, () => ref.read(guardProvider).requireActive());
    // Nor while a question is up: the page may have been tapped on its way in.
    if (me == null || _arriving || _held != null) return;
    final draft = ref.read(readyDraftsProvider).of(me);
    final before = ReadyStep.allDoneBy(me);
    setState(() => _held = before);
    final saved = await askReadyStep(context, step, draft);
    if (!mounted) return;
    if (!saved) return setState(() => _held = null);
    final now = ref.read(currentUserProvider);
    final news = now != null && ReadyStep.allDoneBy(now).length > before.length;
    if (news) unawaited(_scroll.glideTo(0, duration: Motion.base, curve: Motion.ascend));
    setState(() => _held = null);
    if (news && now.role == Role.explorer && TrailReady.of(now).complete) await _arrive();
  }

  /// Lets the last stroke dry. The app itself shows what a new role opens, so
  /// there is no party here.
  Future<void> _arrive() async {
    setState(() => _arriving = true);
    final users = ref.read(usersProvider.notifier);
    if (!Motion.reduced(context)) {
      await Future<void>.delayed(PaintedStone.stroke + Motion.base);
      // Whoever has gone back meanwhile has promised all the same.
      if (!mounted) {
        refusalOf(users.promoteIfTrailReady);
        return;
      }
    }
    _becomeMember();
  }

  void _becomeMember() {
    attemptDo(context, () => ref.read(usersProvider.notifier).promoteIfTrailReady());
    if (mounted) setState(() => _arriving = false);
  }

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    // Signed out from under this page: it is on its way off the screen.
    if (me == null) return const Scaffold();
    final done = ReadyStep.allDoneBy(me);
    final ready = done.length == ReadyStep.values.length;
    final feet = ref.feet;
    return TrailPage(
      controller: _scroll,
      onBack: _leave,
      title: ready ? 'You are trail-ready' : 'Get trail-ready',
      lede: ready
          ? 'This is what a leader knows about you.'
          : 'A leader has to know you before you walk together.',
      bottom: _bottom(me, ready),
      children: Ascend.all([
        _Progress(me: me, strokes: _held ?? done),
        const SizedBox(height: 22),
        RowGroup(
          children: [
            for (final step in ReadyStep.values)
              _StepRow(
                step: step,
                done: done.contains(step),
                detail: readyDetail(
                  step,
                  me,
                  height: (metres) => Format.altitude(metres, feet: feet),
                ),
                onTap: () => _ask(step),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 19, color: context.palette.inkSoft),
            const SizedBox(width: 10),
            Expanded(
              child: Text('$whoSeesHealth $whereHealthIsKept', style: Type.small.soft(context)),
            ),
          ],
        ),
      ]),
    );
  }

  Widget _bottom(AppUser me, bool ready) {
    final next = ReadyStep.nextFor(me);
    if (next != null) return SunButton(label: readyAction(next, me), onPressed: () => _ask(next));
    if (me.role == Role.explorer) {
      return SunButton(
        label: 'Become a member',
        busy: _arriving,
        onPressed: _arriving ? null : _becomeMember,
      );
    }
    if (!RolePolicy.can(me.role, Permission.bookTreks)) {
      return SunButton(label: 'Go home', onPressed: () => context.go(Routes.home));
    }
    return switch (ref.watch(trekByIdProvider(widget.trekId ?? ''))) {
      null => SunButton(label: 'Find a trek', onPressed: () => context.go(Routes.explore)),
      final trek => SunButton(
        label: 'Book ${trek.name}',
        onPressed: () => goOnToBooking(GoRouter.of(context), trek.id),
      ),
    };
  }
}

/// The stone with its strokes, and how many are left in words.
class _Progress extends StatelessWidget {
  const _Progress({required this.me, required this.strokes});

  final AppUser me;
  final Set<ReadyStep> strokes;

  @override
  Widget build(BuildContext context) {
    final of = ReadyStep.values.length, left = of - strokes.length;
    final large = largeText(context);
    final stone = Semantics(
      image: true,
      label: 'Your milestone. ${strokes.length} of $of strokes painted',
      excludeSemantics: true,
      child: PaintedStone(
        strokes: {for (final step in strokes) step.index},
        of: of,
        from: Role.explorer.cap,
        // Everyone else keeps the colour they already have.
        to: me.role == Role.explorer ? Role.member.cap : me.role.cap,
        width: large ? 112 : 128,
        child: Text(
          me.initials,
          textScaler: TextScaler.noScaling,
          style: Type.figure(54).copyWith(color: StonePaint.ink),
        ),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: AnimatedSwitcher(
                  duration: Motion.settle,
                  transitionBuilder: (child, a) => ScaleTransition(
                    scale: a,
                    child: FadeTransition(opacity: a, child: child),
                  ),
                  child: Text(
                    '${strokes.length}',
                    key: ValueKey(strokes.length),
                    textScaler: TextScaler.noScaling,
                    style: Type.figure(64).ink(context),
                  ),
                ),
              ),
              TextSpan(text: ' of $of', style: Type.title.soft(context)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          left > 0
              ? 'Do them in any order. Booking opens with the fourth.'
              : me.role == Role.explorer
              ? 'All four strokes are on.'
              : 'Tap an answer to change it. Keep it up to date before a trek.',
          style: Type.body.soft(context),
        ),
      ],
    );
    // Room for the handle of the brush, which reaches above the stone.
    return Padding(
      padding: const EdgeInsets.only(top: 22, left: 4),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [stone, const SizedBox(height: 14), words],
            )
          : Row(
              children: [
                stone,
                const SizedBox(width: 26),
                Expanded(child: words),
              ],
            ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.done,
    required this.detail,
    required this.onTap,
  });

  final ReadyStep step;
  final bool done;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .015,
      label: '${step.title}, ${done ? 'done' : 'to do'}. $detail',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: Motion.settle,
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: done ? c.sun : c.sunken, shape: BoxShape.circle),
              child: Icon(
                done ? Icons.check_rounded : step.icon,
                size: 21,
                color: done ? c.onSun : c.ink,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title, style: Type.heading.ink(context)),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Type.small.soft(context),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}
