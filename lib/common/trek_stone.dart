import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/scenery/diorama.dart';
import '../core/scenery/noise.dart' show clamp01, lerp;
import '../core/theme/palette.dart';
import '../core/theme/space.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/ui/layout.dart';
import '../core/ui/milestone.dart';
import '../core/ui/snug_text.dart';
import '../core/util/format.dart';
import '../data/store/treks.dart';
import '../domain/domain.dart';
import 'attempt.dart';
import 'scene_hero.dart';
import 'units.dart';

/// A trek as a milestone: its country in the arch, its name and height on the
/// stone. Tapping it opens the trek, with the scene growing into the page.
class TrekStone extends ConsumerStatefulWidget {
  const TrekStone({
    required this.trek,
    this.width = 216,
    this.height,
    this.onTap,
    this.alive = true,
    this.shift,
    this.note,
    this.noteTone = Tone.plain,
    this.canSave = true,
    super.key,
  });

  final Trek trek;
  final double width;

  /// Defaults to a stone half again as tall as it is wide.
  final double? height;

  /// Replaces opening the trek.
  final VoidCallback? onTap;

  /// Whether the scene moves. Turn off in long lists.
  final bool alive;
  final ValueListenable<Offset>? shift;

  /// A short status in the scene, such as "3 seats left".
  final String? note;
  final Tone noteTone;
  final bool canSave;

  @override
  ConsumerState<TrekStone> createState() => _TrekStoneState();
}

class _TrekStoneState extends ConsumerState<TrekStone> {
  void _open() {
    if (widget.onTap case final tap?) return tap();
    SceneFlight.owner.value = this;
    context.push(Routes.trek(widget.trek.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final trek = widget.trek;
    final height = widget.height ?? widget.width * 1.5;
    final saved = ref.watch(savedTreksProvider.select((ids) => ids.contains(trek.id)));
    // A closed trek says so wherever it turns up, unless the screen has
    // something more pressing to say about it.
    final note = widget.note ?? (trek.isClosed ? trek.access.label : null);
    final noteTone = widget.note == null ? Tone.warn : widget.noteTone;
    return SizedBox(
      width: widget.width,
      height: height,
      child: Stack(
        children: [
          Pressable(
            onTap: _open,
            depth: .025,
            focusRadius: BorderRadius.circular(18),
            label:
                '${trek.name}, ${trek.region.label}, ${ref.altitude(trek.high.altitudeM)}, '
                '${Format.days(trek.days)}, ${trek.difficulty.label}${note == null ? '' : ', $note'}',
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ShapeDecoration(
                shape: StoneBorder(foot: 18, side: BorderSide(color: c.line)),
              ),
              child: ClipPath(
                clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 18)),
                child: ColoredBox(
                  color: c.surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            SceneHero.card(
                              trekId: trek.id,
                              scene: trek.scene,
                              card: this,
                              child: Diorama(
                                scene: trek.scene,
                                alive: widget.alive,
                                shift: widget.shift,
                              ),
                            ),
                            if (note != null)
                              Positioned(left: 12, bottom: 11, child: Tag(note, tone: noteTone)),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(15, 11, 15, 15),
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trek.devanagari,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Type.hindi(13.5).soft(context),
                              ),
                              SnugText(
                                trek.name,
                                style: Type.title.copyWith(color: c.ink, fontSize: 19),
                              ),
                              const SizedBox(height: 9),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(child: AltitudeFigure(trek.high.altitudeM, size: 25)),
                                  Peaks(
                                    level: trek.difficulty.index + 1,
                                    label: trek.difficulty.label,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (widget.canSave)
            Positioned(
              right: 10,
              top: height - _slab(context) - 46,
              child: SaveButton(trekId: trek.id, saved: saved, size: 38),
            ),
        ],
      ),
    );
  }

  /// Height of the painted face, so the heart can rest just above it.
  double _slab(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return 11 + 15 + 9 + scale.scale(13.5) * 1.3 + scale.scale(19) * 1.15 + scale.scale(25);
  }
}

/// "3,810 m" with a quiet unit, in whichever unit this person uses.
class AltitudeFigure extends ConsumerWidget {
  const AltitudeFigure(this.metres, {this.size = 28, this.color, super.key});

  final num metres;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final feet = ref.feet;
    return Text.rich(
      TextSpan(
        text: Format.count(Format.altitudeValue(metres, feet: feet)),
        style: Type.figure(size).copyWith(color: color ?? c.ink),
        children: [
          TextSpan(
            text: feet ? ' ft' : ' m',
            style: Type.figure(size * .58, weight: 560).copyWith(color: color ?? c.inkSoft),
          ),
        ],
      ),
      maxLines: 1,
    );
  }
}

/// The heart. Beats once when something is saved.
class SaveButton extends ConsumerWidget {
  const SaveButton({
    required this.trekId,
    this.saved,
    this.size = 46,
    this.onScene = true,
    super.key,
  });

  final String trekId;
  final bool? saved;
  final double size;
  final bool onScene;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool on = saved ?? ref.watch(savedTreksProvider).contains(trekId);
    return TweenAnimationBuilder<double>(
      key: ValueKey(on),
      tween: Tween(begin: on ? .7 : 1, end: 1),
      duration: Motion.settle,
      curve: Curves.elasticOut,
      builder: (_, s, child) =>
          Transform.scale(scale: Motion.reduced(context) ? 1 : s, child: child),
      child: RoundAction(
        icon: on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        label: on ? 'Saved. Tap to remove' : 'Save for later',
        active: on,
        onScene: onScene,
        size: size,
        onPressed: () =>
            attemptDo(context, () => ref.read(savedTreksProvider.notifier).toggle(trekId)),
      ),
    );
  }
}

/// A trek on one line, for results and pickers.
class TrekLine extends ConsumerStatefulWidget {
  const TrekLine({required this.trek, this.onTap, this.trailing, this.detail, super.key});

  final Trek trek;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Replaces region, length and height.
  final String? detail;

  @override
  ConsumerState<TrekLine> createState() => _TrekLineState();
}

class _TrekLineState extends ConsumerState<TrekLine> {
  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    return Pressable(
      onTap:
          widget.onTap ??
          () {
            SceneFlight.owner.value = this;
            context.push(Routes.trek(trek.id));
          },
      depth: .015,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 62,
              height: 74,
              child: SceneHero.card(
                trekId: trek.id,
                scene: trek.scene,
                card: this,
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 9)),
                  child: Diorama(scene: trek.scene, alive: false),
                ),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trek.name, style: Type.heading.ink(context)),
                  const SizedBox(height: 3),
                  Text(
                    widget.detail ??
                        '${trek.region.label}  ·  ${Format.days(trek.days)}  ·  ${ref.altitude(trek.high.altitudeM)}',
                    style: Type.small.soft(context),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Peaks(level: trek.difficulty.index + 1, height: 12),
                      const SizedBox(width: 7),
                      Text(trek.difficulty.label, style: Type.caption.soft(context)),
                      if (trek.isClosed) ...[
                        const SizedBox(width: 9),
                        Flexible(child: Tag(trek.access.label, tone: Tone.warn)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (widget.trailing != null) ...[const SizedBox(width: 12), widget.trailing!],
          ],
        ),
      ),
    );
  }
}

/// Milestones along a road. They settle one at a time, grow as they arrive,
/// and the country behind each arch slides as you pass it.
class StoneRail extends StatefulWidget {
  const StoneRail({
    required this.treks,
    this.width = 216,
    this.height,
    this.noteFor,
    this.canSave = true,
    super.key,
  });

  final List<Trek> treks;
  final double width;
  final double? height;

  /// A short status for each stone.
  final ({String text, Tone tone})? Function(Trek trek)? noteFor;
  final bool canSave;

  @override
  State<StoneRail> createState() => _StoneRailState();
}

class _StoneRailState extends State<StoneRail> {
  final _scroll = ScrollController();
  final _shifts = <ValueNotifier<Offset>>[];

  static const _gap = 14.0;

  double get _step => widget.width + _gap;
  double get _height => widget.height ?? widget.width * 1.5;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_slide);
    _fill();
  }

  @override
  void didUpdateWidget(StoneRail old) {
    super.didUpdateWidget(old);
    _fill();
  }

  void _fill() {
    while (_shifts.length < widget.treks.length) {
      _shifts.add(ValueNotifier(Offset.zero));
    }
  }

  void _slide() {
    if (Motion.reduced(context)) return;
    for (final (i, s) in _shifts.indexed) {
      final away = i - _scroll.offset / _step;
      if (away.abs() < 3) s.value = Offset((away * .8).clamp(-1.6, 1.6), 0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final s in _shifts) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.only(left: Space.gutter, right: Space.gutter - _gap),
      physics: _StonePhysics(_step),
      itemExtent: _step,
      itemCount: widget.treks.length,
      itemBuilder: (context, i) {
        final trek = widget.treks[i];
        final note = widget.noteFor?.call(trek);
        return AnimatedBuilder(
          animation: _scroll,
          builder: (context, child) {
            final away = i - (_scroll.hasClients ? _scroll.offset / _step : 0.0);
            final near = Motion.reduced(context) ? 1.0 : clamp01(1 - away.abs());
            return Transform.scale(
              scale: lerp(.94, 1, near),
              alignment: Alignment.bottomLeft,
              child: child,
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(right: _gap),
            child: TrekStone(
              trek: trek,
              width: widget.width,
              height: _height,
              shift: _shifts[i],
              note: note?.text,
              noteTone: note?.tone ?? Tone.plain,
              canSave: widget.canSave,
            ),
          ),
        );
      },
    ),
  );
}

/// Comes to rest with a stone at the margin.
class _StonePhysics extends ScrollPhysics {
  const _StonePhysics(this.step, {super.parent});

  final double step;

  @override
  _StonePhysics applyTo(ScrollPhysics? ancestor) =>
      _StonePhysics(step, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics p, double velocity) {
    if ((velocity <= 0 && p.pixels <= p.minScrollExtent) ||
        (velocity >= 0 && p.pixels >= p.maxScrollExtent)) {
      return super.createBallisticSimulation(p, velocity);
    }
    final coast = p.pixels + velocity * .16;
    final target = ((coast / step).round() * step).clamp(p.minScrollExtent, p.maxScrollExtent);
    final tolerance = toleranceFor(p);
    if ((target - p.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, p.pixels, target, velocity, tolerance: tolerance);
  }

  @override
  SpringDescription get spring => SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 420),
    bounce: .05,
  );

  @override
  bool get allowImplicitScrolling => false;
}

/// Days, distance and height in one row.
class TrekFacts extends ConsumerWidget {
  const TrekFacts({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    return Wrap(
      spacing: 26,
      runSpacing: 14,
      children: [
        Figure(
          value: '${trek.days}',
          unit: trek.days == 1 ? 'day' : 'days',
          label: trek.difficulty.label,
        ),
        Figure(value: '${trek.distanceKm.round()}', unit: 'km', label: 'On foot'),
        Figure(
          value: Format.count(Format.altitudeValue(trek.high.altitudeM, feet: feet)),
          unit: feet ? 'ft' : 'm',
          label: 'Highest point',
        ),
      ],
    );
  }
}
