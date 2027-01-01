import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// A stone with a round button on its shoulder. The arch leaves that corner
/// free, so the button can be big enough for a finger and covers nothing.
class Shouldered extends StatelessWidget {
  const Shouldered({required this.badge, required this.child, super.key});

  final Widget badge, child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      Positioned(right: -6, top: -6, child: badge),
    ],
  );
}

/// The round button itself, 46 across to the finger and 38 to the eye.
class StoneBadge extends StatelessWidget {
  const StoneBadge({
    required this.label,
    required this.onTap,
    required this.child,
    this.selected,
    this.fill,
    this.line,
    this.weight = 1,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final bool? selected;

  /// Default to the surface and its hairline.
  final Color? fill, line;
  final double weight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .08,
      selected: selected,
      label: label,
      focusRadius: BorderRadius.circular(23),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: AnimatedContainer(
          duration: Motion.base,
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill ?? c.surface,
            shape: BoxShape.circle,
            border: Border.all(color: line ?? c.line, width: weight),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Keeps a trek for later, or lets it go. Beats once when it is kept.
class StoneHeart extends ConsumerWidget {
  const StoneHeart(this.trek, {super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final saved = ref.watch(savedTreksProvider.select((ids) => ids.contains(trek.id)));
    return StoneBadge(
      label: saved ? '${trek.name} is saved. Tap to remove' : 'Save ${trek.name} for later',
      onTap: () => attemptDo(context, () => ref.read(savedTreksProvider.notifier).toggle(trek.id)),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(saved),
        tween: Tween(begin: saved && !Motion.reduced(context) ? .6 : 1, end: 1),
        duration: Motion.settle,
        curve: Curves.elasticOut,
        builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
        child: Icon(
          saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 19,
          color: saved ? c.ink : c.inkSoft,
        ),
      ),
    );
  }
}

/// For an `AnimatedSwitcher` whose child may come back before it has gone.
///
/// The fade it uses by default is keyed by its child, so going there and back
/// in a hurry puts the same key on screen twice, which is an error.
Widget plainFade(Widget child, Animation<double> opacity) =>
    FadeTransition(opacity: opacity, child: child);
