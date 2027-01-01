import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';
import 'trek_status.dart';

/// Turns the road into the map and back. Floats above both.
class ViewSwitch extends StatelessWidget {
  const ViewSwitch({required this.onMap, required this.onToggle, super.key});

  final bool onMap;
  final VoidCallback onToggle;

  static const double height = 50;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onToggle,
      label: onMap ? 'Show as stones' : 'Show on the map',
      focusRadius: BorderRadius.circular(height / 2),
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(height / 2)),
        child: AnimatedSize(
          duration: Motion.base,
          curve: Motion.ascend,
          child: AnimatedSwitcher(
            duration: Motion.quick,
            child: Row(
              key: ValueKey(onMap),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  onMap ? Icons.view_agenda_outlined : Icons.map_outlined,
                  size: 20,
                  color: c.night ? c.surface : c.sun,
                ),
                const SizedBox(width: 9),
                Text(
                  onMap ? 'Stones' : 'Map',
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                  style: Type.label.copyWith(color: c.surface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A trek beside the road. When the order changes it walks from where it stood
/// to its new place.
class RoadsideStone extends ConsumerStatefulWidget {
  const RoadsideStone({
    required this.trek,
    required this.place,
    required this.order,
    required this.month,
    required this.rises,
    super.key,
  });

  final Trek trek;
  final Rect place;
  final int order;
  final int month;

  /// Whether it rises into place the first time. Only for those in sight when
  /// the screen opens; the rest is simply there when someone scrolls to it.
  final bool rises;

  @override
  ConsumerState<RoadsideStone> createState() => _RoadsideStoneState();
}

class _RoadsideStoneState extends ConsumerState<RoadsideStone> with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(vsync: this, duration: Motion.settle, value: 1);
  late final bool _rises = widget.rises;
  Offset _from = Offset.zero;

  Offset get _away => _from * (1 - Motion.cross.transform(_walk.value));

  @override
  void didUpdateWidget(RoadsideStone old) {
    super.didUpdateWidget(old);
    if (old.order == widget.order || Motion.reduced(context)) return;
    _from = old.place.topLeft + _away - widget.place.topLeft;
    _walk.forward(from: 0);
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final note = ref.noteOf(widget.trek, widget.month);
    // On the smallest phones the heart would cover the note, and whether a
    // trek is closed matters more. It can still be saved on its own page.
    final narrow = widget.place.width < 150;
    final stone = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: TrekStone(
        trek: widget.trek,
        width: widget.place.width,
        height: widget.place.height,
        alive: false,
        note: note.text,
        noteTone: note.tone,
        canSave: !narrow,
      ),
    );
    return AnimatedBuilder(
      animation: _walk,
      builder: (context, child) => Transform.translate(offset: _away, child: child),
      child: _rises ? Ascend(order: widget.order.clamp(0, 5), child: stone) : stone,
    );
  }
}
